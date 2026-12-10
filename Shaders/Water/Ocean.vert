#version 450

// Includes
#include "../Common/Vertex.glsl"
#include "../Common/Entities.glsl"
#include "../Common/Materials.glsl"
#include "../Common/Uniforms.glsl"
#include "Waves.glsl"

// Uniforms
uniform int OceanWaveIterations = 8;
uniform float OceanWaveDistance = 1200.0;

// Outputs
out vec4 vertexWorldPosition;
out vec4 vertexCameraPosition;
out vec4 TexCoords;
out vec3 normal;
out vec3 tangent;
out vec3 bitangent;
out vec3 emissioncolor;
out vec4 color;
out flat uint EntityIndex;

void main()
{
	Material material;
	UnpackMaterial(uint(MaterialIndex[0]), material);

	UnpackedEntity entity = UnpackEntity(EntityID);
	mat4 mat = entity.matrix;
	color = entity.color;
	emissioncolor = entity.emission;

	EntityIndex = EntityID;

	// 世界空间基础顶点位置与连续波浪纹理坐标
	vertexWorldPosition = mat * vec4(VertexPosition, 1.0);
	TexCoords.xy = vertexWorldPosition.xz * 0.02;
	TexCoords.zw = VertexTexCoords;
	TexCoords.xyz -= material.texturescroll.xyz * (float(CurrentTime) / 1000.0);

	mat3 nmat;
	nmat[0] = normalize(mat[0].xyz);
	nmat[1] = normalize(mat[1].xyz);
	nmat[2] = normalize(mat[2].xyz);
	tangent = nmat * VertexTangent;
	bitangent = nmat * VertexBitangent;
	normal = nmat * VertexNormal;

	// 世界空间连续轻缓长波起伏（随距离平滑衰减，保证 20km 远景稳定）
	if (material.displacement.x > 0.0)
	{
		float dist = length(vertexWorldPosition.xyz - CameraPosition);
		float m = clamp(1.0 - dist / OceanWaveDistance, 0.0, 1.0);
		m = m * m;
		if (m > 0.001)
		{
			float iters = max(3.0, float(OceanWaveIterations) * m);
			float w = getwaves(vertexWorldPosition.xz * 0.08, iters, 0.8);
			float swell = sin(vertexWorldPosition.x * 0.035 + float(CurrentTime) * 0.0007)
						* cos(vertexWorldPosition.z * 0.030 + float(CurrentTime) * 0.00055);
			float disp = ((w - 0.5) * material.displacement.x + swell * 0.05) * m;
			vertexWorldPosition.xyz += normal * disp;
		}
	}

	gl_Position = CameraProjectionMatrix * vertexWorldPosition;
}
