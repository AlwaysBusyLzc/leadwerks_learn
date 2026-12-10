//------------------------------------------------------
// Kuban 20km 高画质物理海洋着色器
// 基于引擎 Water_Transparent.glsl 增强：世界空间连续波浪、Beer-Lambert 水深吸收、
// 太阳 GGX 高光闪烁、次表面散射、海岸泡沫与远景大气雾融合
//------------------------------------------------------

uniform uvec4 Probes;
uniform int CountProbes = 0;
uniform mat4 LightMatrix[4];
uniform vec3 FadeDistance[8];
uniform uvec4 ProbeIndex;
uniform float OceanNormalDistance = 4500.0;
uniform float OceanNormalIterations = 14.0;

//------------------------------------------------------
// Includes
//------------------------------------------------------

#include "../Common/Uniforms.glsl"
#include "../Common/Constants.glsl"
#include "../Common/Entities.glsl"
#include "../Lighting/OpticalDensity.glsl"

//------------------------------------------------------
// Samplers
//------------------------------------------------------

layout(binding = 0) uniform sampler2D BaseColorMap;
layout(binding = 1) uniform sampler2D NormalMap;
layout(binding = 2) uniform sampler2D MetallicRoughnessMap;
layout(binding = 3) uniform sampler2D DisplacementMap;
layout(binding = 4) uniform sampler2D EmissionMap;
layout(binding = 13) uniform sampler2D Lut_GGX;
layout(binding = 14) uniform samplerCube DiffuseEnvironmentMap;
layout(binding = 15) uniform samplerCube SpecularEnvironmentMap;
layout(binding = 12) uniform samplerCubeArray DiffuseMap;
layout(binding = 11) uniform samplerCubeArray SpecularMap;

#ifdef MSAASAMPLES
layout(binding = 10) uniform sampler2DMS DepthBuffer;
#else
layout(binding = 10) uniform sampler2D DepthBuffer;
#endif

//------------------------------------------------------
// Constants
//------------------------------------------------------

#define TEXTURE_0 1u
#define TEXTURE_1 2u
#define TEXTURE_2 4u
#define TEXTURE_3 8u
#define TEXTURE_4 16u

//------------------------------------------------------
// Inputs
//------------------------------------------------------

in vec4 color;
in vec3 normal;
in vec4 TexCoords;
in vec3 tangent;
in vec3 bitangent;
in vec4 vertexWorldPosition;
in vec3 emissioncolor;
in flat uint EntityIndex;

//------------------------------------------------------
// Lighting & Foam Includes
//------------------------------------------------------

#include "../Common/Materials.glsl"
#include "../Lighting/Light.glsl"
#include "../Lighting/DrawIBL.glsl"
#include "../Lighting/DrawProbe.glsl"
#include "../Editor/RenderModes.glsl"
#include "Waves.glsl"

float DepthToPosition(in float depth, in vec2 depthrange)
{
	return depthrange.x / (depthrange.y - depth * (depthrange.y - depthrange.x)) * depthrange.y;
}

// 计算世界空间海岸拍岸泡沫与深海白浪沫
float ComputeOceanFoam(in vec2 worldXZ, in float dz, in float waveHeight)
{
	float t = float(CurrentTime) * 0.00018;
	float f1 = texture(NormalMap, worldXZ * 0.22 + vec2(t * 0.7, t * 0.4)).r;
	float f2 = texture(NormalMap, worldXZ * 0.48 - vec2(t * 0.45, -t * 0.6)).b;
	float b1 = texture(MetallicRoughnessMap, worldXZ * 0.58 + vec2(-t * 0.9, t * 0.5)).r;
	float b2 = texture(MetallicRoughnessMap, worldXZ * 1.15 + vec2(t * 0.6, -t * 0.8)).r;

	float bubble = clamp((b1 + b2 - 0.92) * 2.6, 0.0, 1.0);
	float pattern = clamp((f1 * 0.6 + f2 * 0.5) - 0.15, 0.0, 1.0);

	// 岸线拍岸浪环（水深 dz < 3.2m）
	float shoreZone = clamp(1.0 - dz / 3.2, 0.0, 1.0);
	float surfBand = 0.5 + 0.5 * sin(dz * 5.5 - float(CurrentTime) * 0.0025 + f1 * 4.0);
	float shoreFoam = shoreZone * shoreZone * mix(0.55, 1.0, surfBand) * mix(pattern, 1.0, 0.55) * (0.45 + 0.55 * bubble);
	// 贴岸细密白沫边线与波碎浪花
	float lipLine = smoothstep(0.08, 0.25, dz) * (1.0 - smoothstep(0.28, 0.95, dz));
	shoreFoam = max(shoreFoam, lipLine * (0.68 + 0.32 * bubble));

	// 深海锐利浪尖碎白沫（高阈值防模糊白斑）
	float crest = smoothstep(0.75, 0.93, waveHeight) * bubble * pattern;
	return clamp(shoreFoam + crest * 0.55, 0.0, 1.0);
}

//------------------------------------------------------
// Outputs
//------------------------------------------------------

layout(location = 0) out vec4 Out_Albedo;
layout(location = 1) out vec4 Out_Normal;
layout(location = 2) out float Out_ZPosition;
layout(location = 3) out vec4 Out_IORRoughness;
layout(location = 4) out vec4 Out_SSRStrength;
layout(location = 5) out vec4 Out_SSRNormal;
layout(location = 6) out vec4 Out_SSROcclusionRoughnessMetal;
layout(location = 7) out vec4 Out_SSRAlbedo;

void main()
{
	float depth1 = texelFetch(DepthBuffer, ivec2(gl_FragCoord.x, gl_FragCoord.y), 0).r;
	depth1 = DepthToPosition(depth1, CameraRange);
	float depth2 = DepthToPosition(gl_FragCoord.z, CameraRange);
	float dz = max(depth1 - depth2, 0.0);

	Material material;
	UnpackMaterial(uint(MaterialIndex[0]), material);

	vec3 position = vertexWorldPosition.xyz;
	vec3 v = normalize(CameraPosition - position);
	float dist = length(position - CameraPosition);
	float fogdistance = dist;

	//------------------------------------------------------
	// 多尺度世界空间海浪法线（近景微纹 + 中景涌浪 + 远景柔和消隐防闪烁）
	//------------------------------------------------------

	float distNorm = clamp(dist / OceanNormalDistance, 0.0, 1.0);
	float detailFade = 1.0 - smoothstep(0.0, 1.0, distNorm);
	float grazingFade = sin(radians(clamp(abs(dot(normal, v)), 0.0, 1.0) * 90.0));

	vec3 n = normal;
	float waveHeight = 0.0;
	if (detailFade > 0.002)
	{
		// 轻量域扭曲打破规则网格干涉，保留自然海洋涌浪质感
		vec2 warpedXZ = position.xz + vec2(sin(position.z * 0.031 + float(CurrentTime) * 0.0002), cos(position.x * 0.027 - float(CurrentTime) * 0.00018)) * 3.2;
		float iters = mix(8.0, OceanNormalIterations, 1.0 - smoothstep(0.0, 0.75, distNorm));
		float swellAmp = mix(0.08, 0.24, grazingFade) * pow(detailFade, 1.25);
		float wh1 = 0.0;
		vec3 wnSwell = waveNormal(warpedXZ * 0.26, 0.04, swellAmp, iters, 0.82, wh1);
		wnSwell = wnSwell.xzy;

		// 近中景风浪波纹（0..550m 平滑叠加）
		float chopFade = 1.0 - smoothstep(60.0, 550.0, dist);
		if (chopFade > 0.005)
		{
			float wh2 = 0.0;
			vec3 wnChop = waveNormal(position.xz * 1.12, 0.02, 0.19 * chopFade * grazingFade, 7.0, 1.18, wh2);
			wnChop = wnChop.xzy;
			wnSwell.xy += wnChop.xy * 0.68;
			waveHeight = mix(wh1, max(wh1, wh2), 0.45);
		}
		else
		{
			waveHeight = wh1;
		}

		// 近岸高频细微涟漪（0..140m）
		float microFade = 1.0 - smoothstep(20.0, 140.0, dist);
		if (microFade > 0.005)
		{
			float wh3 = 0.0;
			vec3 wnMicro = waveNormal(position.xz * 3.8, 0.015, 0.12 * microFade * grazingFade, 5.0, 1.55, wh3);
			wnMicro = wnMicro.xzy;
			wnSwell.xy += wnMicro.xy * 0.35;
		}

		wnSwell.xy *= material.normalscale;
		wnSwell = normalize(wnSwell);
		n = normalize(tangent.xyz * wnSwell.x + bitangent * wnSwell.y + normal * wnSwell.z);
	}
	if (!gl_FrontFacing) n *= -1.0;

	Out_Normal.rgb = n * 0.5 + 0.5;
	Out_SSRNormal = Out_Normal;

	//------------------------------------------------------
	// 物理光学水体颜色、浅滩透光与深度吸收（Beer-Lambert）
	//------------------------------------------------------

	vec3 shallowColor = vec3(0.03, 0.48, 0.52);  // 近岸浅滩清澈翡翠蓝绿（线性空间）
	vec3 deepColor = sRGBToLinear(color.rgb * material.diffuseColor.rgb); // 深海湛蓝主色调

	// RGB 分通道吸光率：红光加速吸收避免浅滩泥黄色透出，呈现热带珊瑚碧海质感
	vec3 beerTrans = exp(-dz * vec3(0.75, 0.28, 0.16) * max(material.opticaldensity * 2.8, 0.5));
	float depthFactor = clamp(1.0 - beerTrans.r, 0.0, 1.0);
	float deepFactor = clamp(1.0 - beerTrans.g, 0.0, 1.0);

	vec3 waterBody = mix(shallowColor, deepColor, deepFactor);

	// 海岸泡沫与波峰白沫
	float foamMask = 0.0;
	if ((RenderMode == RENDERMODE_TEXTUREDLIGHTING || RenderMode == RENDERMODE_LIGHTING) && ((TextureFlags & 6u) == 6u))
	{
		foamMask = ComputeOceanFoam(position.xz, dz, waveHeight);
	}

	// Schlick Fresnel（水面 F0 ≈ 0.02）
	float NdotV = clamp(dot(n, v), 0.001, 1.0);
	float fresnel = 0.02 + 0.98 * pow(1.0 - NdotV, 5.0);

	// 透明度：浅水区清澈透出海底沙纹同时保有翡翠蓝体色，随水深自然趋向深海不透明
	float baseAlpha = mix(max(material.diffuseColor.a, 0.34), 0.95, pow(depthFactor, 0.65));
	float finalAlpha = clamp(mix(baseAlpha, 0.98, fresnel * 0.85), 0.0, 1.0);
	finalAlpha = max(finalAlpha, foamMask * 0.92);

	// 海岸极浅水体边缘柔化（消除与地形交线硬边）
	if (dz < material.edgesoftness && material.edgesoftness > 0.0)
	{
		finalAlpha *= clamp(dz / material.edgesoftness, 0.0, 1.0);
	}

	Out_Albedo = vec4(waterBody, finalAlpha);
	Out_Normal.a = finalAlpha;
	Out_SSRNormal.a = finalAlpha;
	Out_SSRAlbedo.rgb = linearTosRGB(waterBody);
	Out_SSRAlbedo.a = finalAlpha;

	//------------------------------------------------------
	// 粗糙度与金属度（用于 SSR 与 IBL）
	//------------------------------------------------------

	float roughness = clamp(mix(0.03, 0.14, distNorm * 0.7) + foamMask * 0.65, 0.02, 0.95);
	float metalness = material.metalness * (1.0 - foamMask);

	Out_IORRoughness.r = (material.ior - 1.0) * 0.25;
	Out_IORRoughness.g = roughness;
	Out_IORRoughness.a = finalAlpha;

	Out_SSROcclusionRoughnessMetal.r = 1.0;
	Out_SSROcclusionRoughnessMetal.g = roughness;
	Out_SSROcclusionRoughnessMetal.b = metalness;
	Out_SSROcclusionRoughnessMetal.a = finalAlpha;

	//------------------------------------------------------
	// 直接太阳高光、海浪次表面散射与环境光反射（IBL + Probe）
	//------------------------------------------------------

	if (RenderMode == RENDERMODE_TEXTUREDLIGHTING || RenderMode == RENDERMODE_LIGHTING)
	{
		float perceptualRoughness = clamp(roughness, 0.03, 1.0);
		vec3 f0 = mix(vec3(0.02), waterBody, metalness);
		vec3 c_diff = mix(waterBody, vec3(0.0), metalness);

		float alphaProbe = 0.0;
		vec3 diffuse = vec3(0.0);
		vec3 specular = vec3(0.0);

		for (int k = 0; k < CountProbes; ++k)
		{
			float a = 0.0;
			vec3 pdiffuse = vec3(0.0);
			vec3 pspecular = vec3(0.0);
			DrawProbe(ProbeIndex[k], waterBody, n, position, pdiffuse, pspecular, 1.0, perceptualRoughness, metalness, a, LightMatrix[k], BackgroundColor, FadeDistance[k * 2 + 0], FadeDistance[k * 2 + 1], 0);
			diffuse = mix(diffuse, pdiffuse * a, a);
			specular = mix(specular, pspecular * a, a);
			alphaProbe += a;
		}
		if (alphaProbe < 1.0)
		{
			vec3 skydiffuse = vec3(0.0);
			vec3 skyspecular = vec3(0.0);
			DrawIBL(skydiffuse, skyspecular, 1.0, n, v, perceptualRoughness, c_diff, f0, 1.0, 1.0, 0);
			diffuse += skydiffuse * (1.0 - alphaProbe);
			specular += skyspecular * (1.0 - alphaProbe);
		}

		// 直接太阳光高光（在海面形成真实波光粼粼日道）与次表面散射
		vec3 sunL = normalize(-SunDirection);
		vec3 sunLin = sRGBToLinear(SunColor.rgb);
		float sunNdotL = clamp(dot(n, sunL), 0.0, 1.0);
		vec3 halfVec = normalize(sunL + v);
		float NdotH = clamp(dot(n, halfVec), 0.0, 1.0);
		float VdotH = clamp(dot(v, halfVec), 0.0, 1.0);

		// 锐利太阳闪烁高光 + 柔和大尺度水面眩光
		vec3 sunSpecSharp = BRDF_specularGGX(vec3(0.02), vec3(1.0), 0.045, 1.0, VdotH, sunNdotL, NdotV, NdotH);
		vec3 sunSpecBroad = BRDF_specularGGX(vec3(0.02), vec3(1.0), 0.22, 0.35, VdotH, sunNdotL, NdotV, NdotH);
		vec3 sunGlitter = sunLin * sunNdotL * (sunSpecSharp * 1.4 + sunSpecBroad * 0.45) * (1.0 - foamMask * 0.85);

		// 海浪波峰次表面散射（迎光波脊透出翠绿海光）
		vec3 sssDir = normalize(sunL + n * 0.55);
		float sss = pow(clamp(dot(v, -sssDir), 0.0, 1.0), 3.5) * (0.35 + 0.65 * clamp(waveHeight, 0.0, 1.0));
		vec3 sssColor = vec3(0.04, 0.38, 0.34) * sunLin * sss * (1.0 - foamMask);

		// 泡沫受光照（环境天光 + 太阳漫反射）
		vec3 foamLit = vec3(0.88, 0.91, 0.94) * (sunLin * sunNdotL * 0.55 + vec3(0.45) * SkyIntensity);

		vec3 waterLit = mix(waterBody * 0.35 + diffuse + sssColor, foamLit, foamMask)
					  + specular * (0.65 + 1.35 * fresnel) * (1.0 - foamMask * 0.7)
					  + sunGlitter;

		Out_Albedo.rgb = waterLit;
	}

	//------------------------------------------------------
	// 20km 大气远景雾效融合
	//------------------------------------------------------

	if (FogColor.a > 0.0)
	{
		float fogstrength = (1.0 - transmittance(FogDensity, fogdistance)) * FogColor.a;
		Out_Albedo.rgb = mix(Out_Albedo.rgb, sRGBToLinear(FogColor.rgb), fogstrength);
	}

	//------------------------------------------------------
	// Render Mode
	//------------------------------------------------------

	if (RenderMode == RENDERMODE_TEXTURED || RenderMode == RENDERMODE_COLORED || RenderMode == RENDERMODE_COLOREDSHADED)
	{
		Out_Albedo.rgb = RenderModeColor(RenderMode, Out_Albedo.rgb, Out_Normal.rgb);
		Out_Albedo.a = 1.0;
	}

	// 预乘 Alpha 以匹配 Transparency.glsl 合成
	Out_Albedo.rgb *= Out_Albedo.a;

	if ((RenderFlags & RENDERFLAGS_DEPTHMASK) != 0)
	{
		Out_SSRStrength = vec4(1.0 - foamMask * 0.8, 1.0 - foamMask * 0.8, 1.0 - foamMask * 0.8, Out_Normal.a);
	}
	else
	{
		Out_SSRStrength = vec4(0.0, 0.0, 0.0, Out_Normal.a);
	}

	Out_ZPosition = (inverse(CameraMatrix) * vertexWorldPosition).z;
	Out_ZPosition = PositionToDepth(Out_ZPosition, CameraRange);
	if ((material.flags & MATERIAL_SIMPLEREFRACTION) != 0) Out_ZPosition *= -1.0;
}
