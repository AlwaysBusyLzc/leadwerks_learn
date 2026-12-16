# -*- coding: utf-8 -*-
"""
KayKit Adventurers 开源角色资产拆分、材质改色与 UI 图标生成工具。

功能说明：
1. 从下载的 KayKit Adventurers 资源包（Characters/gltf/*.glb 与 Assets/gltf/*.gltf）
   提取公用主控骨架 avatar_rig.glb，并逐部位拆分为 61 个共享同一骨骼索引的独立部件 .glb。
2. 生成 6 套角色/素体 PBR 调色板贴图与 Leadwerks .mat 材质文件。
3. 使用 Pillow 绘制 7 个空槽位图标与 42 件可穿戴装备 UI 图标（共 49 张 128x128 PNG）。
4. 输出清单 manifest.json 与 baker_tasks.lua 至中转目录，供 Leadwerks 引擎批量烘焙为 .mdl 与 .dds。

依赖环境：Python 3.9+、numpy、Pillow
使用示例：
    python Tools/Avatar/build_avatar_assets.py --pack-dir "D:/Assets/KayKit-Character-Pack-Adventures-1.0"
"""

import argparse
import copy
import io
import json
import math
import os
import struct
import sys

import numpy as np
from PIL import Image, ImageDraw

# 默认按当前脚本位于 <项目根>/Tools/Avatar/ 自动定位项目根目录
DEFAULT_PROJ_DIR = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))

# 筛选保留的公用骨骼动画名称（来自 KayKit 角色包内置 76 条骨骼动画）
KEEP_ANIMS = {
    "Idle",
    "Unarmed_Idle",
    "Walking_A",
    "Running_A",
    "Cheer",
    "1H_Melee_Attack_Chop",
    "Spellcast_Raise",
    "Block",
}


def resolve_pack_dir(pack_dir: str) -> str:
    """解析资源包根目录，自动兼容仓库根目录与 addons 子目录结构。"""
    pack_dir = os.path.abspath(pack_dir)
    nested = os.path.join(pack_dir, "addons", "kaykit_character_pack_adventures")
    if os.path.isdir(nested):
        return nested
    if os.path.isdir(os.path.join(pack_dir, "Characters", "gltf")):
        return pack_dir
    raise FileNotFoundError(
        f"未找到有效 KayKit 资源目录（缺少 Characters/gltf）：{pack_dir}"
    )


def load_glb(path: str):
    """读取二进制 .glb 文件，返回 (gltf_json, bin_bytes)。"""
    with open(path, "rb") as f:
        _magic, _ver, _length = struct.unpack("<III", f.read(12))
        clen, _ctype = struct.unpack("<II", f.read(8))
        gltf = json.loads(f.read(clen).decode("utf-8"))
        blen, _btype = struct.unpack("<II", f.read(8))
        bin_data = f.read(blen)
    return gltf, bin_data


def load_gltf(path: str):
    """读取分离式 .gltf + .bin 文件，返回 (gltf_json, bin_bytes)。"""
    with open(path, "r", encoding="utf-8") as f:
        gltf = json.load(f)
    buf_uri = gltf["buffers"][0]["uri"]
    with open(os.path.join(os.path.dirname(path), buf_uri), "rb") as f:
        bin_data = f.read()
    return gltf, bin_data


def save_glb(path: str, gltf: dict, bin_bytes: bytes):
    """按 glTF 2.0 4 字节对齐要求写出标准二进制 .glb 文件。"""
    json_bytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
    while len(json_bytes) % 4 != 0:
        json_bytes += b" "
    bin_bytes = bytearray(bin_bytes)
    while len(bin_bytes) % 4 != 0:
        bin_bytes.append(0)
    total = 12 + 8 + len(json_bytes) + 8 + len(bin_bytes)
    with open(path, "wb") as f:
        f.write(struct.pack("<III", 0x46546C67, 2, total))
        f.write(struct.pack("<II", len(json_bytes), 0x4E4F534A))
        f.write(json_bytes)
        f.write(struct.pack("<II", len(bin_bytes), 0x004E4942))
        f.write(bin_bytes)


def trs_to_mat4(t=None, r=None, s=None):
    """将 glTF 的平移/四元数旋转/缩放分量合成为 4x4 齐次变换矩阵。"""
    t = t or [0.0, 0.0, 0.0]
    r = r or [0.0, 0.0, 0.0, 1.0]
    s = s or [1.0, 1.0, 1.0]
    x, y, z, w = r
    rot = np.array([
        [1 - 2 * (y * y + z * z), 2 * (x * y - z * w),     2 * (x * z + y * w),     0],
        [2 * (x * y + z * w),     1 - 2 * (x * x + z * z), 2 * (y * z - x * w),     0],
        [2 * (x * z - y * w),     2 * (y * z + x * w),     1 - 2 * (x * x + y * y), 0],
        [0, 0, 0, 1],
    ], dtype=np.float64)
    scale = np.diag([s[0], s[1], s[2], 1.0])
    trans = np.eye(4, dtype=np.float64)
    trans[:3, 3] = t
    return trans @ rot @ scale


def fill_swatch_cell(img_arr, col, row, top_rgb, bot_rgb):
    """填充 KayKit 8x4 调色板网格中的指定色块（带垂直渐变）。"""
    h, w, _ = img_arr.shape
    cw, ch = w // 8, h // 4
    x0, x1 = col * cw, (col + 1) * cw
    y0, y1 = row * ch, (row + 1) * ch
    for y in range(y0, y1):
        t = (y - y0) / max(1, (y1 - y0 - 1))
        r = int(top_rgb[0] * (1 - t) + bot_rgb[0] * t)
        g = int(top_rgb[1] * (1 - t) + bot_rgb[1] * t)
        b = int(top_rgb[2] * (1 - t) + bot_rgb[2] * t)
        img_arr[y, x0:x1, 0] = r
        img_arr[y, x0:x1, 1] = g
        img_arr[y, x0:x1, 2] = b
        img_arr[y, x0:x1, 3] = 255


def build_textures_and_materials(tex_src_dir: str, staging_tex: str, mat_out_dir: str):
    """生成 6 套角色纹理 PNG（含黄金圣骑改色与无甲素体常服改色）及 Leadwerks PBR .mat 材质。"""
    os.makedirs(staging_tex, exist_ok=True)
    os.makedirs(mat_out_dir, exist_ok=True)

    base_names = ["knight", "barbarian", "mage", "rogue"]
    for name in base_names:
        im = Image.open(os.path.join(tex_src_dir, f"{name}_texture.png")).convert("RGBA")
        im = im.resize((512, 512), Image.Resampling.BILINEAR)
        im.save(os.path.join(staging_tex, f"{name}_albedo.png"))

    # 生成黄金圣骑变体（基于 knight_texture 改色）
    kn = Image.open(os.path.join(tex_src_dir, "knight_texture.png")).convert("RGBA").resize((512, 512))
    pal_arr = np.array(kn)
    # 钢甲区 -> 璀璨圣金
    for cell in [(3, 0), (4, 0), (6, 0), (7, 0), (2, 1), (3, 1)]:
        fill_swatch_cell(pal_arr, cell[0], cell[1], (244, 206, 108), (176, 126, 38))
    # 副银边 -> 圣洁象牙白
    fill_swatch_cell(pal_arr, 1, 1, (242, 245, 248), (195, 204, 214))
    # 披风/徽记 -> 皇家深蓝
    fill_swatch_cell(pal_arr, 0, 1, (48, 122, 228), (22, 62, 148))
    fill_swatch_cell(pal_arr, 2, 2, (48, 122, 228), (22, 62, 148))
    # 内衬暗部 -> 深蓝钢
    fill_swatch_cell(pal_arr, 7, 1, (54, 68, 92), (32, 42, 60))
    Image.fromarray(pal_arr).save(os.path.join(staging_tex, "paladin_albedo.png"))

    # 生成素体无甲常服（基于 rogue_texture 改色：亚麻布短衫 + 裸露皮肤手臂 + 简朴长裤布鞋）
    rg = Image.open(os.path.join(tex_src_dir, "rogue_texture.png")).convert("RGBA").resize((512, 512))
    base_arr = np.array(rg)
    # 绿风衣 -> 暖米白亚麻短衫
    fill_swatch_cell(base_arr, 0, 1, (222, 208, 186), (178, 162, 140))
    fill_swatch_cell(base_arr, 1, 1, (236, 225, 206), (196, 182, 160))
    # 护腕/手套色块 (5,2) -> 暖肉色裸手（与面部 (0,0) 匹配）
    fill_swatch_cell(base_arr, 5, 2, (246, 190, 152), (218, 156, 118))
    # 腰带扣 -> 朴素灰铜，腰带 -> 素麻褐
    fill_swatch_cell(base_arr, 3, 0, (148, 142, 134), (105, 98, 90))
    fill_swatch_cell(base_arr, 5, 0, (176, 148, 118), (138, 112, 86))
    fill_swatch_cell(base_arr, 6, 0, (162, 134, 106), (124, 98, 76))
    # 长裤 (7,1) -> 素灰蓝布裤；鞋 (3,2) -> 简朴浅褐布鞋
    fill_swatch_cell(base_arr, 7, 1, (86, 94, 108), (58, 64, 76))
    fill_swatch_cell(base_arr, 3, 2, (152, 126, 102), (112, 90, 70))
    Image.fromarray(base_arr).save(os.path.join(staging_tex, "base_albedo.png"))

    # 写出 Leadwerks 5 PBR 材质文件（路径相对于 Materials/Avatar/ 目录）
    mat_specs = {
        "base":      {"metallic": 0.02, "roughness": 0.82, "spec": 0.18},
        "knight":    {"metallic": 0.38, "roughness": 0.42, "spec": 0.48},
        "paladin":   {"metallic": 0.55, "roughness": 0.34, "spec": 0.60},
        "barbarian": {"metallic": 0.08, "roughness": 0.74, "spec": 0.24},
        "mage":      {"metallic": 0.05, "roughness": 0.78, "spec": 0.22},
        "rogue":     {"metallic": 0.10, "roughness": 0.66, "spec": 0.26},
    }
    for name, sp in mat_specs.items():
        mat_data = {
            "material": {
                "alphacutoff": 0.5,
                "backfaceculling": True,
                "backfacelighting": False,
                "blendmode": 0,
                "blendsmoothing": 0.5,
                "depthmask": True,
                "depthtest": True,
                "displacement": [0.0, 0.0],
                "displacementblend": 1.0,
                "edgesoftness": 0.0,
                "emission": [0.0, 0.0, 0.0],
                "metallic": sp["metallic"],
                "nondirectional": False,
                "normalscale": 1.0,
                "occlusion": 1.0,
                "opticaldensity": 1.0,
                "pickmode": True,
                "refractionmodel": 0,
                "roughness": sp["roughness"],
                "saturation": 1.0,
                "shaderfamily": "Shaders/PBR.fam",
                "shadow": True,
                "specularcolor": [1.0, 1.0, 1.0],
                "specularweight": sp["spec"],
                "tessellation": False,
                "texture0": f"./{name}_albedo.dds",
                "texturescroll": [0.0, 0.0, 0.0],
                "thickness": 0.25,
                "vertexeffect": 0,
            }
        }
        with open(os.path.join(mat_out_dir, f"{name}.mat"), "w", encoding="utf-8") as f:
            json.dump(mat_data, f, indent="\t")


def export_master_rig_glb(src_gltf, src_bin, out_path):
    """导出公用主控骨架与骨骼动画 GLB（内置微米级隐藏锚点三角面保证引擎有效更新骨骼矩阵）。"""
    nodes = copy.deepcopy(src_gltf["nodes"])
    name_to_idx = {n.get("name"): i for i, n in enumerate(nodes)}
    skin = copy.deepcopy(src_gltf["skins"][0])
    joint_set = set(skin["joints"])
    rig_idx = name_to_idx["Rig"]

    keep_nodes = set(joint_set) | {rig_idx}
    old_to_new = {}
    new_nodes = []
    for i in sorted(keep_nodes):
        old_to_new[i] = len(new_nodes)
        new_nodes.append(copy.deepcopy(nodes[i]))

    new_rig_idx = old_to_new[rig_idx]
    for n in new_nodes:
        if "children" in n:
            n["children"] = [old_to_new[c] for c in n["children"] if c in old_to_new]
            if not n["children"]:
                del n["children"]

    # 添加微米级隐藏网格节点（位于胸腔内部 (0, 0.65, 0)，尺寸约 0.001m，确保模型有效且不可见）
    tiny_node_idx = len(new_nodes)
    new_nodes.append({"name": "AvatarRigAnchor", "mesh": 0, "skin": 0})
    new_nodes[new_rig_idx].setdefault("children", []).insert(0, tiny_node_idx)

    new_skin = {
        "name": "Rig",
        "inverseBindMatrices": skin["inverseBindMatrices"],
        "joints": [old_to_new[j] for j in skin["joints"]],
    }

    new_anims = []
    for anim in src_gltf.get("animations", []):
        if anim.get("name") in KEEP_ANIMS:
            na = copy.deepcopy(anim)
            na["channels"] = [ch for ch in na["channels"] if ch["target"]["node"] in old_to_new]
            for ch in na["channels"]:
                ch["target"]["node"] = old_to_new[ch["target"]["node"]]
            new_anims.append(na)

    new_bin = bytearray()
    new_bvs = []
    new_accs = []
    acc_remap = {}

    def copy_accessor(old_idx):
        if old_idx in acc_remap:
            return acc_remap[old_idx]
        acc = copy.deepcopy(src_gltf["accessors"][old_idx])
        bv = src_gltf["bufferViews"][acc["bufferView"]]
        comp_sizes = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
        type_counts = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
        elem_sz = comp_sizes[acc["componentType"]] * type_counts[acc["type"]]
        stride = bv.get("byteStride", elem_sz)
        start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        count = acc["count"]
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        off = len(new_bin)
        if stride == elem_sz:
            new_bin.extend(src_bin[start:start + count * elem_sz])
        else:
            for k in range(count):
                new_bin.extend(src_bin[start + k * stride:start + k * stride + elem_sz])
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": off, "byteLength": count * elem_sz})
        acc["bufferView"] = bv_idx
        acc.pop("byteOffset", None)
        nidx = len(new_accs)
        new_accs.append(acc)
        acc_remap[old_idx] = nidx
        return nidx

    def add_buf(raw_bytes, comp_type, count, typ, mins=None, maxs=None):
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        off = len(new_bin)
        new_bin.extend(raw_bytes)
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": off, "byteLength": len(raw_bytes)})
        acc = {"bufferView": bv_idx, "componentType": comp_type, "count": count, "type": typ}
        if mins is not None:
            acc["min"] = mins
            acc["max"] = maxs
        idx = len(new_accs)
        new_accs.append(acc)
        return idx

    pos_acc = add_buf(
        struct.pack("<9f", 0.0, 0.65, 0.0, 0.001, 0.65, 0.0, 0.0, 0.651, 0.0),
        5126, 3, "VEC3", [0.0, 0.65, 0.0], [0.001, 0.651, 0.0]
    )
    nrm_acc = add_buf(struct.pack("<9f", 0.0, 0.0, 1.0, 0.0, 0.0, 1.0, 0.0, 0.0, 1.0), 5126, 3, "VEC3")
    uv_acc = add_buf(struct.pack("<6f", 0.5, 0.5, 0.5, 0.5, 0.5, 0.5), 5126, 3, "VEC2")
    jnt_acc = add_buf(struct.pack("<12B", 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0), 5121, 3, "VEC4")
    wgt_acc = add_buf(struct.pack("<12f", 1.0, 0, 0, 0, 1.0, 0, 0, 0, 1.0, 0, 0, 0), 5126, 3, "VEC4")
    idx_acc = add_buf(struct.pack("<3H", 0, 1, 2), 5123, 3, "SCALAR")

    new_skin["inverseBindMatrices"] = copy_accessor(new_skin["inverseBindMatrices"])
    for anim in new_anims:
        for samp in anim["samplers"]:
            samp["input"] = copy_accessor(samp["input"])
            samp["output"] = copy_accessor(samp["output"])

    # 内嵌 4x4 占位图片
    tiny_png = Image.new("RGBA", (4, 4), (200, 200, 200, 255))
    buf = io.BytesIO()
    tiny_png.save(buf, format="PNG")
    raw_img = buf.getvalue()
    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    img_off = len(new_bin)
    new_bin.extend(raw_img)
    img_bv = len(new_bvs)
    new_bvs.append({"buffer": 0, "byteOffset": img_off, "byteLength": len(raw_img)})

    out_gltf = {
        "asset": {"version": "2.0", "generator": "KayKitSplitter"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [new_rig_idx]}],
        "nodes": new_nodes,
        "meshes": [{
            "name": "RigAnchorMesh",
            "primitives": [{
                "attributes": {
                    "POSITION": pos_acc,
                    "NORMAL": nrm_acc,
                    "TEXCOORD_0": uv_acc,
                    "JOINTS_0": jnt_acc,
                    "WEIGHTS_0": wgt_acc,
                },
                "indices": idx_acc,
                "material": 0,
            }]
        }],
        "skins": [new_skin],
        "materials": [{
            "name": "anchor_mat",
            "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.5}
        }],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987}],
        "images": [{"name": "tiny", "mimeType": "image/png", "bufferView": img_bv}],
        "accessors": new_accs,
        "bufferViews": new_bvs,
        "buffers": [{"byteLength": len(new_bin)}],
        "animations": new_anims,
    }
    save_glb(out_path, out_gltf, new_bin)


def export_part_skinned(src_gltf, src_bin, node_name, bone_name_override=None, extra_local_mat=None, out_path=None):
    """导出独立部件 GLB（支持原生多骨骼蒙皮部件，及向单骨骼逆绑定矩阵烘焙的刚体挂件）。"""
    nodes = copy.deepcopy(src_gltf["nodes"])
    name_to_idx = {n.get("name"): i for i, n in enumerate(nodes)}
    skin = copy.deepcopy(src_gltf["skins"][0])
    joint_set = set(skin["joints"])
    target_idx = name_to_idx[node_name]
    rig_idx = name_to_idx["Rig"]

    keep_nodes = set(joint_set) | {rig_idx, target_idx}
    old_to_new = {}
    new_nodes = []
    for i in sorted(keep_nodes):
        old_to_new[i] = len(new_nodes)
        new_nodes.append(copy.deepcopy(nodes[i]))

    new_rig_idx = old_to_new[rig_idx]
    new_target_idx = old_to_new[target_idx]

    # 从原骨骼子节点中摘除目标网格节点，统一挂回 Rig 根下以避免 Leadwerks 导入错位
    for idx_n, n in enumerate(new_nodes):
        if "children" in n:
            if idx_n == new_rig_idx:
                n["children"] = [old_to_new[c] for c in n["children"] if c in old_to_new]
            else:
                n["children"] = [
                    old_to_new[c]
                    for c in n["children"]
                    if c in old_to_new and old_to_new[c] != new_target_idx
                ]
            if not n["children"]:
                del n["children"]

    new_nodes[new_rig_idx].setdefault("children", [])
    if new_target_idx not in new_nodes[new_rig_idx]["children"]:
        new_nodes[new_rig_idx]["children"].insert(0, new_target_idx)

    t_node = new_nodes[new_target_idx]
    orig_t = t_node.pop("translation", None)
    orig_r = t_node.pop("rotation", None)
    orig_s = t_node.pop("scale", None)
    old_mesh_idx = t_node["mesh"]
    t_node["mesh"] = 0
    t_node["skin"] = 0

    new_skin = {
        "name": "Rig",
        "inverseBindMatrices": skin["inverseBindMatrices"],
        "joints": [old_to_new[j] for j in skin["joints"]],
    }

    bake_mat = None
    target_joint_idx = None
    if bone_name_override:
        joint_names = [nodes[j].get("name") for j in skin["joints"]]
        target_joint_idx = joint_names.index(bone_name_override)
        ibm_acc = src_gltf["accessors"][skin["inverseBindMatrices"]]
        bv = src_gltf["bufferViews"][ibm_acc["bufferView"]]
        off = bv.get("byteOffset", 0) + ibm_acc.get("byteOffset", 0)
        vals = struct.unpack_from("<16f", src_bin, off + target_joint_idx * 64)
        ibm = np.array(vals, dtype=np.float64).reshape((4, 4)).T
        bind_m = np.linalg.inv(ibm)
        node_m = trs_to_mat4(orig_t, orig_r, orig_s)
        if extra_local_mat is not None:
            node_m = extra_local_mat @ node_m
        bake_mat = bind_m @ node_m

    old_mesh = copy.deepcopy(src_gltf["meshes"][old_mesh_idx])
    acc_remap = {}
    new_accessors = []
    new_bvs = []
    new_bin = bytearray()

    def copy_accessor(old_idx):
        if old_idx in acc_remap:
            return acc_remap[old_idx]
        acc = copy.deepcopy(src_gltf["accessors"][old_idx])
        bv = src_gltf["bufferViews"][acc["bufferView"]]
        comp_sizes = {5120: 1, 5121: 1, 5122: 2, 5123: 2, 5125: 4, 5126: 4}
        type_counts = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT2": 4, "MAT3": 9, "MAT4": 16}
        elem_sz = comp_sizes[acc["componentType"]] * type_counts[acc["type"]]
        stride = bv.get("byteStride", elem_sz)
        start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        count = acc["count"]
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        new_off = len(new_bin)
        if stride == elem_sz:
            new_bin.extend(src_bin[start:start + count * elem_sz])
        else:
            for k in range(count):
                s = start + k * stride
                new_bin.extend(src_bin[s:s + elem_sz])
        new_bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": new_off, "byteLength": count * elem_sz})
        acc["bufferView"] = new_bv_idx
        acc.pop("byteOffset", None)
        new_idx = len(new_accessors)
        new_accessors.append(acc)
        acc_remap[old_idx] = new_idx
        return new_idx

    def create_transformed_vec3(old_idx, mat, is_normal):
        acc = copy.deepcopy(src_gltf["accessors"][old_idx])
        bv = src_gltf["bufferViews"][acc["bufferView"]]
        start = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        stride = bv.get("byteStride", 12)
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        off = len(new_bin)
        mins = [1e9, 1e9, 1e9]
        maxs = [-1e9, -1e9, -1e9]
        rot3 = mat[:3, :3]
        for k in range(acc["count"]):
            x, y, z = struct.unpack_from("<fff", src_bin, start + k * stride)
            if not is_normal:
                v = mat @ np.array([x, y, z, 1.0])
                vx, vy, vz = float(v[0]), float(v[1]), float(v[2])
            else:
                v = rot3 @ np.array([x, y, z])
                ln = float(np.linalg.norm(v)) or 1.0
                vx, vy, vz = float(v[0] / ln), float(v[1] / ln), float(v[2] / ln)
            mins[0] = min(mins[0], vx); mins[1] = min(mins[1], vy); mins[2] = min(mins[2], vz)
            maxs[0] = max(maxs[0], vx); maxs[1] = max(maxs[1], vy); maxs[2] = max(maxs[2], vz)
            new_bin.extend(struct.pack("<fff", vx, vy, vz))
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": off, "byteLength": acc["count"] * 12})
        acc["bufferView"] = bv_idx
        acc.pop("byteOffset", None)
        if not is_normal:
            acc["min"] = mins
            acc["max"] = maxs
        nidx = len(new_accessors)
        new_accessors.append(acc)
        return nidx

    def create_constant_skin_attrs(count, jidx):
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        j_off = len(new_bin)
        new_bin.extend(struct.pack("<4B", jidx, 0, 0, 0) * count)
        j_bv = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": j_off, "byteLength": count * 4})
        j_acc = len(new_accessors)
        new_accessors.append({"bufferView": j_bv, "componentType": 5121, "count": count, "type": "VEC4"})

        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        w_off = len(new_bin)
        new_bin.extend(struct.pack("<4f", 1.0, 0.0, 0.0, 0.0) * count)
        w_bv = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": w_off, "byteLength": count * 16})
        w_acc = len(new_accessors)
        new_accessors.append({"bufferView": w_bv, "componentType": 5126, "count": count, "type": "VEC4"})
        return j_acc, w_acc

    used_mat = 0
    for prim in old_mesh["primitives"]:
        if "material" in prim:
            used_mat = prim["material"]
            prim["material"] = 0
        if bake_mat is not None:
            vcount = src_gltf["accessors"][prim["attributes"]["POSITION"]]["count"]
            prim["attributes"]["POSITION"] = create_transformed_vec3(prim["attributes"]["POSITION"], bake_mat, False)
            if "NORMAL" in prim["attributes"]:
                prim["attributes"]["NORMAL"] = create_transformed_vec3(prim["attributes"]["NORMAL"], bake_mat, True)
            if "TEXCOORD_0" in prim["attributes"]:
                prim["attributes"]["TEXCOORD_0"] = copy_accessor(prim["attributes"]["TEXCOORD_0"])
            j_acc, w_acc = create_constant_skin_attrs(vcount, target_joint_idx)
            prim["attributes"]["JOINTS_0"] = j_acc
            prim["attributes"]["WEIGHTS_0"] = w_acc
        else:
            for k in list(prim["attributes"].keys()):
                prim["attributes"][k] = copy_accessor(prim["attributes"][k])
        if "indices" in prim:
            prim["indices"] = copy_accessor(prim["indices"])

    new_skin["inverseBindMatrices"] = copy_accessor(new_skin["inverseBindMatrices"])

    new_mat = copy.deepcopy(src_gltf["materials"][used_mat])
    tex_idx = new_mat.get("pbrMetallicRoughness", {}).get("baseColorTexture", {}).get("index", 0)
    img_idx = src_gltf["textures"][tex_idx]["source"]
    old_img = copy.deepcopy(src_gltf["images"][img_idx])
    ibv = src_gltf["bufferViews"][old_img["bufferView"]]
    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    img_off = len(new_bin)
    raw_img = src_bin[ibv.get("byteOffset", 0):ibv.get("byteOffset", 0) + ibv["byteLength"]]
    new_bin.extend(raw_img)
    img_bv_idx = len(new_bvs)
    new_bvs.append({"buffer": 0, "byteOffset": img_off, "byteLength": len(raw_img)})
    old_img["bufferView"] = img_bv_idx
    if "baseColorTexture" in new_mat.get("pbrMetallicRoughness", {}):
        new_mat["pbrMetallicRoughness"]["baseColorTexture"]["index"] = 0

    out_gltf = {
        "asset": {"version": "2.0", "generator": "KayKitSplitter"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [new_rig_idx]}],
        "nodes": new_nodes,
        "meshes": [old_mesh],
        "skins": [new_skin],
        "materials": [new_mat],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": copy.deepcopy(src_gltf.get("samplers", [{"magFilter": 9729, "minFilter": 9987}])),
        "images": [old_img],
        "accessors": new_accessors,
        "bufferViews": new_bvs,
        "buffers": [{"byteLength": len(new_bin)}],
    }
    save_glb(out_path, out_gltf, new_bin)


def export_external_asset_skinned(rig_gltf, rig_bin, asset_gltf, asset_bin, asset_dir, bone_name, local_mat, out_path):
    """将独立静态 .gltf 资产（如箭袋 quiver、彩金双手剑）绑定至指定骨骼并导出同骨架蒙皮 GLB。"""
    nodes = copy.deepcopy(rig_gltf["nodes"])
    name_to_idx = {n.get("name"): i for i, n in enumerate(nodes)}
    skin = copy.deepcopy(rig_gltf["skins"][0])
    joint_set = set(skin["joints"])
    rig_idx = name_to_idx["Rig"]

    keep_nodes = set(joint_set) | {rig_idx}
    old_to_new = {}
    new_nodes = []
    for i in sorted(keep_nodes):
        old_to_new[i] = len(new_nodes)
        new_nodes.append(copy.deepcopy(nodes[i]))

    new_rig_idx = old_to_new[rig_idx]
    for n in new_nodes:
        if "children" in n:
            n["children"] = [old_to_new[c] for c in n["children"] if c in old_to_new]
            if not n["children"]:
                del n["children"]

    ext_node_idx = len(new_nodes)
    new_nodes.append({"name": "ExternalAssetPart", "mesh": 0, "skin": 0})
    new_nodes[new_rig_idx].setdefault("children", []).insert(0, ext_node_idx)

    joint_names = [nodes[j].get("name") for j in skin["joints"]]
    target_joint_idx = joint_names.index(bone_name)
    ibm_acc = rig_gltf["accessors"][skin["inverseBindMatrices"]]
    bv = rig_gltf["bufferViews"][ibm_acc["bufferView"]]
    off = bv.get("byteOffset", 0) + ibm_acc.get("byteOffset", 0)
    vals = struct.unpack_from("<16f", rig_bin, off + target_joint_idx * 64)
    ibm = np.array(vals, dtype=np.float64).reshape((4, 4)).T
    bind_m = np.linalg.inv(ibm)
    bake_mat = bind_m @ local_mat

    new_skin = {
        "name": "Rig",
        "inverseBindMatrices": skin["inverseBindMatrices"],
        "joints": [old_to_new[j] for j in skin["joints"]],
    }

    new_bin = bytearray()
    new_bvs = []
    new_accs = []

    def copy_rig_acc(old_idx):
        acc = copy.deepcopy(rig_gltf["accessors"][old_idx])
        bv_r = rig_gltf["bufferViews"][acc["bufferView"]]
        start = bv_r.get("byteOffset", 0) + acc.get("byteOffset", 0)
        count = acc["count"]
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        o = len(new_bin)
        new_bin.extend(rig_bin[start:start + count * 64])
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": o, "byteLength": count * 64})
        acc["bufferView"] = bv_idx
        acc.pop("byteOffset", None)
        idx = len(new_accs)
        new_accs.append(acc)
        return idx

    def copy_asset_raw(old_idx, elem_sz):
        acc = copy.deepcopy(asset_gltf["accessors"][old_idx])
        bv_a = asset_gltf["bufferViews"][acc["bufferView"]]
        stride = bv_a.get("byteStride", elem_sz)
        start = bv_a.get("byteOffset", 0) + acc.get("byteOffset", 0)
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        o = len(new_bin)
        for k in range(acc["count"]):
            new_bin.extend(asset_bin[start + k * stride:start + k * stride + elem_sz])
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": o, "byteLength": acc["count"] * elem_sz})
        acc["bufferView"] = bv_idx
        acc.pop("byteOffset", None)
        idx = len(new_accs)
        new_accs.append(acc)
        return idx

    def copy_asset_vec3(old_idx, mat, is_normal):
        acc = copy.deepcopy(asset_gltf["accessors"][old_idx])
        bv_a = asset_gltf["bufferViews"][acc["bufferView"]]
        stride = bv_a.get("byteStride", 12)
        start = bv_a.get("byteOffset", 0) + acc.get("byteOffset", 0)
        while len(new_bin) % 4 != 0:
            new_bin.append(0)
        o = len(new_bin)
        mins = [1e9, 1e9, 1e9]
        maxs = [-1e9, -1e9, -1e9]
        rot3 = mat[:3, :3]
        for k in range(acc["count"]):
            x, y, z = struct.unpack_from("<fff", asset_bin, start + k * stride)
            if not is_normal:
                v = mat @ np.array([x, y, z, 1.0])
                vx, vy, vz = float(v[0]), float(v[1]), float(v[2])
            else:
                v = rot3 @ np.array([x, y, z])
                ln = float(np.linalg.norm(v)) or 1.0
                vx, vy, vz = float(v[0] / ln), float(v[1] / ln), float(v[2] / ln)
            mins[0] = min(mins[0], vx); mins[1] = min(mins[1], vy); mins[2] = min(mins[2], vz)
            maxs[0] = max(maxs[0], vx); maxs[1] = max(maxs[1], vy); maxs[2] = max(maxs[2], vz)
            new_bin.extend(struct.pack("<fff", vx, vy, vz))
        bv_idx = len(new_bvs)
        new_bvs.append({"buffer": 0, "byteOffset": o, "byteLength": acc["count"] * 12})
        acc["bufferView"] = bv_idx
        acc.pop("byteOffset", None)
        if not is_normal:
            acc["min"] = mins
            acc["max"] = maxs
        idx = len(new_accs)
        new_accs.append(acc)
        return idx

    old_mesh = copy.deepcopy(asset_gltf["meshes"][0])
    prim = old_mesh["primitives"][0]
    vcount = asset_gltf["accessors"][prim["attributes"]["POSITION"]]["count"]
    prim["attributes"]["POSITION"] = copy_asset_vec3(prim["attributes"]["POSITION"], bake_mat, False)
    prim["attributes"]["NORMAL"] = copy_asset_vec3(prim["attributes"]["NORMAL"], bake_mat, True)
    prim["attributes"]["TEXCOORD_0"] = copy_asset_raw(prim["attributes"]["TEXCOORD_0"], 8)

    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    jo = len(new_bin)
    new_bin.extend(struct.pack("<4B", target_joint_idx, 0, 0, 0) * vcount)
    jbv = len(new_bvs)
    new_bvs.append({"buffer": 0, "byteOffset": jo, "byteLength": vcount * 4})
    j_acc = len(new_accs)
    new_accs.append({"bufferView": jbv, "componentType": 5121, "count": vcount, "type": "VEC4"})

    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    wo = len(new_bin)
    new_bin.extend(struct.pack("<4f", 1.0, 0.0, 0.0, 0.0) * vcount)
    wbv = len(new_bvs)
    new_bvs.append({"buffer": 0, "byteOffset": wo, "byteLength": vcount * 16})
    w_acc = len(new_accs)
    new_accs.append({"bufferView": wbv, "componentType": 5126, "count": vcount, "type": "VEC4"})

    prim["attributes"]["JOINTS_0"] = j_acc
    prim["attributes"]["WEIGHTS_0"] = w_acc
    if "indices" in prim:
        i_acc = asset_gltf["accessors"][prim["indices"]]
        isz = 2 if i_acc["componentType"] == 5123 else 4
        prim["indices"] = copy_asset_raw(prim["indices"], isz)
    prim["material"] = 0

    new_skin["inverseBindMatrices"] = copy_rig_acc(new_skin["inverseBindMatrices"])

    img_uri = asset_gltf["images"][0]["uri"]
    with open(os.path.join(asset_dir, img_uri), "rb") as f:
        raw_img = f.read()
    while len(new_bin) % 4 != 0:
        new_bin.append(0)
    ioff = len(new_bin)
    new_bin.extend(raw_img)
    ibv = len(new_bvs)
    new_bvs.append({"buffer": 0, "byteOffset": ioff, "byteLength": len(raw_img)})

    out_gltf = {
        "asset": {"version": "2.0", "generator": "KayKitSplitter"},
        "scene": 0,
        "scenes": [{"name": "Scene", "nodes": [new_rig_idx]}],
        "nodes": new_nodes,
        "meshes": [old_mesh],
        "skins": [new_skin],
        "materials": [{"name": "ext_mat", "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0, "roughnessFactor": 0.5}}],
        "textures": [{"sampler": 0, "source": 0}],
        "samplers": [{"magFilter": 9729, "minFilter": 9987}],
        "images": [{"name": "ext_tex", "mimeType": "image/png", "bufferView": ibv}],
        "accessors": new_accs,
        "bufferViews": new_bvs,
        "buffers": [{"byteLength": len(new_bin)}],
    }
    save_glb(out_path, out_gltf, new_bin)


def build_all_parts(char_dir: str, asset_dir: str, staging_mdl: str, parts_out_dir: str):
    """从 5 个角色总包与 2 个零散资产提取 1 个主控骨架 GLB + 61 个独立部位 GLB。"""
    os.makedirs(staging_mdl, exist_ok=True)
    os.makedirs(parts_out_dir, exist_ok=True)

    kg, kb = load_glb(os.path.join(char_dir, "Knight.glb"))
    bg, bb = load_glb(os.path.join(char_dir, "Barbarian.glb"))
    mg, mb = load_glb(os.path.join(char_dir, "Mage.glb"))
    rg, rb = load_glb(os.path.join(char_dir, "Rogue.glb"))
    rhg, rhb = load_glb(os.path.join(char_dir, "Rogue_Hooded.glb"))

    manifest = []  # (glb_path, mdl_rel_path, mat_name)

    # 1. 公用主控骨架与动画（提取自 Knight.glb）
    rig_glb = os.path.join(staging_mdl, "avatar_rig.glb")
    export_master_rig_glb(kg, kb, rig_glb)
    manifest.append((rig_glb, "Models/Avatar/avatar_rig.mdl", "base"))

    # 2. 头部 / 面容（4 款基础头型 + 1 款刺客兜帽头）
    heads = [
        (kg, kb, "Knight_Head", "head_knight", "knight"),
        (bg, bb, "Barbarian_Head", "head_barbarian", "barbarian"),
        (mg, mb, "Mage_Head", "head_mage", "mage"),
        (rg, rb, "Rogue_Head", "head_rogue", "rogue"),
        (rhg, rhb, "Rogue_Head_Hooded", "head_rogue_hooded", "rogue"),
    ]
    for g, b, node, out_name, mat in heads:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, None, None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 3. 头盔 / 帽饰（烘焙绑定 head 骨骼）
    helmets = [
        (kg, kb, "Knight_Helmet", "helmet_knight", "knight"),
        (kg, kb, "Knight_Helmet", "helmet_paladin", "paladin"),
        (bg, bb, "Barbarian_Hat", "helmet_barbarian", "barbarian"),
        (mg, mb, "Mage_Hat", "helmet_mage", "mage"),
    ]
    for g, b, node, out_name, mat in helmets:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, "head", None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 4. 胸甲 / 上衣（含无甲素体 base）
    chests = [
        (rg, rb, "Rogue_Body", "chest_base", "base"),
        (kg, kb, "Knight_Body", "chest_knight", "knight"),
        (kg, kb, "Knight_Body", "chest_paladin", "paladin"),
        (bg, bb, "Barbarian_Body", "chest_barbarian", "barbarian"),
        (mg, mb, "Mage_Body", "chest_mage", "mage"),
        (rg, rb, "Rogue_Body", "chest_rogue", "rogue"),
    ]
    for g, b, node, out_name, mat in chests:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, None, None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 5. 护腕 / 手臂（左右臂对称拆开导出）
    arms = [
        (rg, rb, "Rogue", "base", "base"),
        (kg, kb, "Knight", "knight", "knight"),
        (kg, kb, "Knight", "paladin", "paladin"),
        (bg, bb, "Barbarian", "barbarian", "barbarian"),
        (mg, mb, "Mage", "mage", "mage"),
        (rg, rb, "Rogue", "rogue", "rogue"),
    ]
    for g, b, prefix, set_id, mat in arms:
        for side, s_tag in [("Left", "arm_l"), ("Right", "arm_r")]:
            out_name = f"{s_tag}_{set_id}"
            p = os.path.join(staging_mdl, f"{out_name}.glb")
            export_part_skinned(g, b, f"{prefix}_Arm{side}", None, None, p)
            manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 6. 护腿 / 战靴（左右腿对称拆开导出）
    for g, b, prefix, set_id, mat in arms:
        for side, s_tag in [("Left", "leg_l"), ("Right", "leg_r")]:
            out_name = f"{s_tag}_{set_id}"
            p = os.path.join(staging_mdl, f"{out_name}.glb")
            export_part_skinned(g, b, f"{prefix}_Leg{side}", None, None, p)
            manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 7. 披风 / 背饰（绑定 chest 骨骼）
    backs = [
        (kg, kb, "Knight_Cape", "back_knight_cape", "knight"),
        (kg, kb, "Knight_Cape", "back_paladin_cape", "paladin"),
        (bg, bb, "Barbarian_Cape", "back_barbarian_cape", "barbarian"),
        (mg, mb, "Mage_Cape", "back_mage_cape", "mage"),
        (rg, rb, "Rogue_Cape", "back_rogue_cape", "rogue"),
    ]
    for g, b, node, out_name, mat in backs:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, "chest", None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 外部箭袋（绑定 chest 背部，微倾 24°）
    quiver_gltf, quiver_bin = load_gltf(os.path.join(asset_dir, "quiver.gltf"))
    ang = math.radians(24.0)
    q_mat = trs_to_mat4(
        t=[0.04, 0.08, -0.34],
        r=[0.0, 0.0, math.sin(ang * 0.5), math.cos(ang * 0.5)],
        s=[0.95, 0.95, 0.95]
    )
    q_glb = os.path.join(staging_mdl, "back_quiver.glb")
    export_external_asset_skinned(kg, kb, quiver_gltf, quiver_bin, asset_dir, "chest", q_mat, q_glb)
    manifest.append((q_glb, "Models/Avatar/Parts/back_quiver.mdl", "rogue"))

    # 8. 主手武器（绑定 handslot.r）
    weapons = [
        (kg, kb, "1H_Sword", "wpn_sword_1h", "knight"),
        (kg, kb, "2H_Sword", "wpn_sword_2h", "knight"),
        (bg, bb, "1H_Axe", "wpn_axe_1h", "barbarian"),
        (bg, bb, "2H_Axe", "wpn_axe_2h", "barbarian"),
        (mg, mb, "2H_Staff", "wpn_staff", "mage"),
        (mg, mb, "1H_Wand", "wpn_wand", "mage"),
        (rg, rb, "Knife", "wpn_dagger", "rogue"),
        (rg, rb, "1H_Crossbow", "wpn_crossbow", "rogue"),
    ]
    for g, b, node, out_name, mat in weapons:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, "handslot.r", None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    # 外部彩金圣剑（Assets/gltf/sword_2handed_color.gltf）
    gold_sw_gltf, gold_sw_bin = load_gltf(os.path.join(asset_dir, "sword_2handed_color.gltf"))
    sw_mat = trs_to_mat4(t=[0.0, 0.0333, 0.0], r=[0.0, -1.0, 0.0, 0.0], s=[1.0, 1.0, 1.0])
    sw_glb = os.path.join(staging_mdl, "wpn_sword_2h_gold.glb")
    export_external_asset_skinned(kg, kb, gold_sw_gltf, gold_sw_bin, asset_dir, "handslot.r", sw_mat, sw_glb)
    manifest.append((sw_glb, "Models/Avatar/Parts/wpn_sword_2h_gold.mdl", "knight"))

    # 9. 副手装备（绑定 handslot.l）
    offhands = [
        (kg, kb, "Spike_Shield", "off_shield_spike", "knight"),
        (kg, kb, "Badge_Shield", "off_shield_badge", "knight"),
        (kg, kb, "Rectangle_Shield", "off_shield_rect", "knight"),
        (kg, kb, "Round_Shield", "off_shield_round", "knight"),
        (bg, bb, "Barbarian_Round_Shield", "off_shield_barbarian", "barbarian"),
        (mg, mb, "Spellbook_open", "off_spellbook", "mage"),
        (rg, rb, "Knife_Offhand", "off_dagger", "rogue"),
    ]
    for g, b, node, out_name, mat in offhands:
        p = os.path.join(staging_mdl, f"{out_name}.glb")
        export_part_skinned(g, b, node, "handslot.l", None, p)
        manifest.append((p, f"Models/Avatar/Parts/{out_name}.mdl", mat))

    return manifest


def draw_icon(kind, primary, secondary, accent, rarity_col, out_path):
    """使用 Pillow 绘制 128x128 RPG 装备与槽位剪影图标。"""
    sz = 128
    im = Image.new("RGBA", (sz, sz), (16, 20, 30, 255))
    dr = ImageDraw.Draw(im)

    for r in range(60, 0, -2):
        t = 1.0 - r / 60.0
        col = (
            int(16 + (rarity_col[0] - 16) * t * 0.28),
            int(20 + (rarity_col[1] - 20) * t * 0.28),
            int(30 + (rarity_col[2] - 30) * t * 0.28),
            255,
        )
        dr.ellipse([64 - r, 64 - r, 64 + r, 64 + r], fill=col)

    cx = 64
    if kind == "helmet":
        dr.pieslice([26, 22, 102, 102], 180, 360, fill=primary, outline=accent, width=3)
        dr.rectangle([28, 56, 100, 96], fill=primary, outline=accent, width=3)
        dr.rectangle([42, 66, 86, 78], fill=(22, 26, 36, 255))
        dr.line([64, 24, 64, 94], fill=secondary, width=5)
    elif kind == "hat_wizard":
        dr.polygon([(64, 16), (34, 82), (94, 82)], fill=primary, outline=accent, width=3)
        dr.ellipse([14, 72, 114, 98], fill=primary, outline=accent, width=3)
        dr.rectangle([38, 70, 90, 80], fill=secondary)
        dr.rectangle([58, 69, 70, 81], fill=accent)
    elif kind == "hat_bear":
        dr.ellipse([24, 34, 46, 56], fill=primary, outline=accent, width=2)
        dr.ellipse([82, 34, 104, 56], fill=primary, outline=accent, width=2)
        dr.chord([24, 28, 104, 100], 175, 365, fill=primary, outline=accent, width=3)
        dr.polygon([(40, 74), (48, 86), (56, 74)], fill=(235, 235, 240))
        dr.polygon([(72, 74), (80, 86), (88, 74)], fill=(235, 235, 240))
        dr.ellipse([56, 58, 72, 70], fill=(35, 28, 25))
    elif kind == "hood":
        dr.polygon([(64, 20), (26, 98), (102, 98)], fill=primary, outline=accent, width=3)
        dr.ellipse([42, 46, 86, 88], fill=(20, 24, 32, 255))
    elif kind == "chest":
        dr.polygon([(32, 26), (96, 26), (106, 48), (88, 56), (88, 102), (40, 102), (40, 56), (22, 48)],
                   fill=primary, outline=accent, width=3)
        dr.pieslice([48, 16, 80, 38], 0, 180, fill=(16, 20, 30, 255))
        dr.rectangle([40, 76, 88, 86], fill=secondary)
        dr.rectangle([57, 74, 71, 88], fill=accent)
    elif kind == "arms":
        for sx in (-20, 20):
            x = cx + sx
            dr.rounded_rectangle([x - 14, 32, x + 14, 96], radius=6, fill=primary, outline=accent, width=3)
            dr.rectangle([x - 14, 58, x + 14, 68], fill=secondary)
    elif kind == "legs":
        for sx in (-17, 17):
            x = cx + sx
            dr.rectangle([x - 12, 24, x + 12, 86], fill=primary, outline=accent, width=3)
            dr.rounded_rectangle([x - 14, 78, x + 16, 102], radius=5, fill=secondary, outline=accent, width=2)
    elif kind == "cape":
        dr.polygon([(40, 24), (88, 24), (104, 104), (80, 96), (64, 106), (48, 96), (24, 104)],
                   fill=primary, outline=accent, width=3)
        dr.ellipse([36, 22, 50, 34], fill=secondary)
        dr.ellipse([78, 22, 92, 34], fill=secondary)
    elif kind == "quiver":
        dr.polygon([(44, 42), (76, 36), (86, 102), (54, 108)], fill=primary, outline=accent, width=3)
        for dx in (-10, 0, 10):
            dr.line([56 + dx, 42, 46 + dx, 18], fill=secondary, width=4)
            dr.polygon([(46 + dx, 18), (40 + dx, 28), (52 + dx, 28)], fill=accent)
    elif kind == "sword":
        dr.polygon([(94, 20), (104, 24), (96, 36), (52, 80), (42, 70), (86, 26)], fill=primary, outline=accent, width=2)
        dr.line([36, 62, 62, 88], fill=secondary, width=7)
        dr.line([44, 78, 26, 96], fill=accent, width=6)
        dr.ellipse([20, 90, 34, 104], fill=secondary, outline=accent, width=2)
    elif kind == "axe":
        dr.line([32, 98, 92, 32], fill=secondary, width=8)
        dr.pieslice([52, 18, 108, 74], 290, 90, fill=primary, outline=accent, width=3)
    elif kind == "staff":
        dr.line([32, 104, 86, 36], fill=secondary, width=6)
        dr.ellipse([72, 18, 104, 50], fill=primary, outline=accent, width=3)
        dr.ellipse([80, 26, 94, 40], fill=accent)
    elif kind == "wand":
        dr.line([30, 98, 86, 40], fill=secondary, width=6)
        dr.polygon([(84, 24), (98, 28), (94, 44), (80, 38)], fill=primary, outline=accent, width=2)
    elif kind == "dagger":
        dr.polygon([(88, 28), (92, 42), (56, 78), (46, 68)], fill=primary, outline=accent, width=2)
        dr.line([42, 64, 60, 82], fill=secondary, width=5)
        dr.line([48, 76, 32, 92], fill=accent, width=5)
    elif kind == "crossbow":
        dr.arc([24, 24, 104, 86], 200, 340, fill=primary, width=7)
        dr.line([64, 26, 64, 102], fill=secondary, width=8)
        dr.line([30, 52, 64, 72], fill=accent, width=2)
        dr.line([98, 52, 64, 72], fill=accent, width=2)
    elif kind == "shield":
        dr.polygon([(30, 26), (98, 26), (94, 72), (64, 104), (34, 72)], fill=primary, outline=accent, width=4)
        dr.line([64, 28, 64, 98], fill=secondary, width=5)
        dr.line([34, 56, 94, 56], fill=secondary, width=5)
        dr.ellipse([54, 46, 74, 66], fill=accent)
    elif kind == "shield_round":
        dr.ellipse([24, 24, 104, 104], fill=primary, outline=accent, width=5)
        dr.ellipse([48, 48, 80, 80], fill=secondary, outline=accent, width=3)
    elif kind == "book":
        dr.rectangle([24, 30, 64, 98], fill=(238, 238, 242), outline=primary, width=4)
        dr.rectangle([64, 30, 104, 98], fill=(224, 224, 232), outline=primary, width=4)
        dr.line([34, 48, 54, 48], fill=secondary, width=3)
        dr.line([34, 62, 54, 62], fill=secondary, width=3)
        dr.line([74, 48, 94, 48], fill=accent, width=3)
    elif kind.startswith("slot_"):
        sub = kind[5:]
        draw_icon(sub, (56, 64, 80), (76, 86, 104), (98, 110, 132), (32, 38, 52), out_path)
        return

    dr.rectangle([2, 2, sz - 3, sz - 3], outline=rarity_col, width=3)
    im.save(out_path)


def build_ui_icons(staging_ui: str):
    """生成 7 张空槽位与 42 张可穿戴装备 UI 图标。"""
    os.makedirs(staging_ui, exist_ok=True)
    R_COMMON = (130, 142, 162)
    R_UNCOMMON = (56, 208, 128)
    R_RARE = (68, 168, 248)
    R_EPIC = (188, 96, 248)
    R_LEGEND = (246, 198, 72)

    slots = {
        "slot_head": "slot_helmet",
        "slot_chest": "slot_chest",
        "slot_arms": "slot_arms",
        "slot_legs": "slot_legs",
        "slot_back": "slot_cape",
        "slot_mainhand": "slot_sword",
        "slot_offhand": "slot_shield",
    }
    for fname, k in slots.items():
        draw_icon(k, (56, 64, 80), (76, 86, 104), (98, 110, 132), (32, 38, 52), os.path.join(staging_ui, f"{fname}.png"))

    items = [
        ("item_helmet_knight",    "helmet",       (154, 164, 174), (218, 224, 232), (242, 246, 250), R_RARE),
        ("item_helmet_paladin",   "helmet",       (238, 194, 78),  (255, 242, 182), (255, 228, 120), R_LEGEND),
        ("item_helmet_barbarian", "hat_bear",     (142, 114, 92),  (188, 160, 132), (225, 206, 182), R_RARE),
        ("item_helmet_mage",      "hat_wizard",   (94, 88, 148),   (228, 140, 56),  (242, 206, 128), R_EPIC),
        ("item_helmet_hood",      "hood",         (32, 136, 88),   (22, 92, 62),    (112, 226, 158), R_RARE),
        ("item_chest_knight",     "chest",        (152, 162, 172), (178, 122, 74),  (228, 68, 74),   R_RARE),
        ("item_chest_paladin",    "chest",        (236, 192, 76),  (246, 246, 248), (64, 136, 242),  R_LEGEND),
        ("item_chest_barbarian",  "chest",        (86, 118, 142),  (168, 108, 76),  (228, 232, 236), R_RARE),
        ("item_chest_mage",       "chest",        (78, 72, 132),   (216, 136, 56),  (214, 218, 226), R_EPIC),
        ("item_chest_rogue",      "chest",        (28, 126, 86),   (152, 104, 72),  (192, 204, 214), R_UNCOMMON),
        ("item_arms_knight",      "arms",         (152, 162, 172), (218, 138, 76),  (225, 230, 236), R_RARE),
        ("item_arms_paladin",     "arms",         (236, 192, 76),  (245, 245, 248), (255, 232, 132), R_LEGEND),
        ("item_arms_barbarian",   "arms",         (86, 118, 142),  (222, 226, 230), (178, 128, 92),  R_UNCOMMON),
        ("item_arms_mage",        "arms",         (82, 76, 136),   (212, 178, 96),  (198, 194, 228), R_RARE),
        ("item_arms_rogue",       "arms",         (28, 126, 86),   (154, 102, 72),  (194, 206, 198), R_UNCOMMON),
        ("item_legs_knight",      "legs",         (148, 158, 168), (112, 120, 128), (222, 226, 232), R_RARE),
        ("item_legs_paladin",     "legs",         (232, 188, 72),  (242, 242, 246), (255, 228, 120), R_LEGEND),
        ("item_legs_barbarian",   "legs",         (128, 108, 94),  (98, 76, 62),    (224, 226, 230), R_UNCOMMON),
        ("item_legs_mage",        "legs",         (76, 72, 108),   (138, 86, 60),   (186, 178, 212), R_RARE),
        ("item_legs_rogue",       "legs",         (118, 84, 62),   (154, 106, 74),  (198, 178, 148), R_UNCOMMON),
        ("item_back_knight",      "cape",         (206, 48, 60),   (222, 226, 232), (242, 198, 120), R_RARE),
        ("item_back_paladin",     "cape",         (46, 114, 224),  (242, 198, 86),  (255, 232, 148), R_LEGEND),
        ("item_back_barbarian",   "cape",         (122, 98, 84),   (174, 146, 122), (218, 198, 178), R_UNCOMMON),
        ("item_back_mage",        "cape",         (174, 34, 96),   (222, 152, 74),  (238, 186, 218), R_EPIC),
        ("item_back_rogue",       "cape",         (24, 144, 86),   (146, 106, 74),  (118, 228, 156), R_UNCOMMON),
        ("item_back_quiver",      "quiver",       (154, 98, 68),   (210, 178, 134), (72, 214, 122),  R_RARE),
        ("item_wpn_sword_1h",     "sword",        (192, 202, 212), (168, 118, 78),  (232, 238, 244), R_COMMON),
        ("item_wpn_sword_2h",     "sword",        (204, 214, 224), (146, 156, 166), (240, 246, 252), R_RARE),
        ("item_wpn_sword_gold",   "sword",        (226, 234, 244), (246, 198, 66),  (255, 242, 162), R_LEGEND),
        ("item_wpn_axe_1h",       "axe",          (178, 188, 198), (154, 98, 68),   (228, 234, 240), R_UNCOMMON),
        ("item_wpn_axe_2h",       "axe",          (194, 204, 214), (142, 92, 66),   (242, 168, 106), R_EPIC),
        ("item_wpn_staff",        "staff",        (132, 224, 132), (156, 102, 68),  (92, 242, 202),  R_EPIC),
        ("item_wpn_wand",         "wand",         (112, 218, 246), (164, 108, 72),  (192, 242, 255), R_UNCOMMON),
        ("item_wpn_dagger",       "dagger",       (198, 208, 218), (148, 98, 68),   (232, 242, 246), R_UNCOMMON),
        ("item_wpn_crossbow",     "crossbow",     (174, 184, 194), (156, 102, 68),  (236, 208, 152), R_RARE),
        ("item_off_shield_spike", "shield",       (154, 164, 174), (186, 122, 82),  (238, 242, 248), R_EPIC),
        ("item_off_shield_badge", "shield",       (206, 56, 68),   (238, 242, 246), (178, 186, 196), R_RARE),
        ("item_off_shield_rect",  "shield",       (196, 52, 62),   (164, 172, 182), (236, 240, 246), R_RARE),
        ("item_off_shield_round", "shield_round", (202, 54, 66),   (238, 242, 246), (178, 188, 198), R_UNCOMMON),
        ("item_off_shield_barb",  "shield_round", (86, 126, 164),  (228, 234, 240), (168, 178, 188), R_RARE),
        ("item_off_spellbook",    "book",         (192, 48, 102),  (124, 134, 156), (92, 208, 246),  R_EPIC),
        ("item_off_dagger",       "dagger",       (186, 196, 208), (44, 168, 104),  (134, 242, 168), R_RARE),
    ]
    for fname, kind, p, s, a, r in items:
        draw_icon(kind, p, s, a, r, os.path.join(staging_ui, f"{fname}.png"))


def write_baker_tasks_lua(staging_dir: str, tex_dir: str, ui_dir: str, manifest: list, proj_dir: str):
    """生成使用项目相对路径的 baker_tasks.lua 与 manifest.json，供 Leadwerks 烘焙脚本读取。"""
    def to_rel_slash(abs_path: str) -> str:
        return os.path.relpath(abs_path, proj_dir).replace("\\", "/")

    lines = ["local BakerTasks = {}"]
    lines.append("BakerTasks.textures = {")
    for fn in sorted(os.listdir(tex_dir)):
        if fn.endswith(".png"):
            src = to_rel_slash(os.path.join(tex_dir, fn))
            dst = f"Materials/Avatar/{fn[:-4]}.dds"
            lines.append(f'  {{ src = "{src}", dst = "{dst}", compress = true }},')
    lines.append("}")

    lines.append("BakerTasks.icons = {")
    for fn in sorted(os.listdir(ui_dir)):
        if fn.endswith(".png"):
            src = to_rel_slash(os.path.join(ui_dir, fn))
            dst = f"Materials/UI/Avatar/{fn[:-4]}.dds"
            lines.append(f'  {{ src = "{src}", dst = "{dst}", compress = false }},')
    lines.append("}")

    lines.append("BakerTasks.models = {")
    for glb_path, mdl_rel, mat_name in manifest:
        src = to_rel_slash(glb_path)
        lines.append(f'  {{ src = "{src}", dst = "{mdl_rel}", mat = "Materials/Avatar/{mat_name}.mat" }},')
    lines.append("}")
    lines.append("return BakerTasks")

    with open(os.path.join(staging_dir, "baker_tasks.lua"), "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(lines) + "\n")

    # 保存轻量相对路径版 manifest.json
    rel_manifest = [[to_rel_slash(g), m_rel, mat] for g, m_rel, mat in manifest]
    with open(os.path.join(staging_dir, "manifest.json"), "w", encoding="utf-8") as f:
        json.dump(rel_manifest, f, indent=2)


def main():
    parser = argparse.ArgumentParser(description="KayKit 角色换装资产拆分与烘焙准备工具")
    parser.add_argument(
        "--pack-dir",
        required=True,
        help="下载的 KayKit Adventurers 资源包根目录或 addons/kaykit_character_pack_adventures 目录",
    )
    parser.add_argument(
        "--project-dir",
        default=DEFAULT_PROJ_DIR,
        help="Leadwerks 工程根目录（默认为脚本上两级目录）",
    )
    parser.add_argument(
        "--staging-dir",
        default=None,
        help="中间文件输出目录（默认：<project-dir>/Models/Avatar/_staging）",
    )
    args = parser.parse_args()

    pack_dir = resolve_pack_dir(args.pack_dir)
    proj_dir = os.path.abspath(args.project_dir)
    staging_dir = os.path.abspath(
        args.staging_dir or os.path.join(proj_dir, "Models", "Avatar", "_staging")
    )

    char_dir = os.path.join(pack_dir, "Characters", "gltf")
    asset_dir = os.path.join(pack_dir, "Assets", "gltf")
    tex_src_dir = os.path.join(pack_dir, "Textures")

    staging_tex = os.path.join(staging_dir, "tex")
    staging_mdl = os.path.join(staging_dir, "mdl")
    staging_ui = os.path.join(staging_dir, "ui")

    mat_out_dir = os.path.join(proj_dir, "Materials", "Avatar")
    parts_out_dir = os.path.join(proj_dir, "Models", "Avatar", "Parts")

    build_textures_and_materials(tex_src_dir, staging_tex, mat_out_dir)
    manifest = build_all_parts(char_dir, asset_dir, staging_mdl, parts_out_dir)
    build_ui_icons(staging_ui)
    write_baker_tasks_lua(staging_dir, staging_tex, staging_ui, manifest, proj_dir)

    print(
        f"拆分完成：共导出 {len(manifest)} 个 GLB、6 套材质/纹理与 49 张 UI 图标，"
        f"任务清单已写入 {os.path.join(staging_dir, 'baker_tasks.lua')}"
    )


if __name__ == "__main__":
    main()
