// Includes
#include "../Common/StorageBufferBindings.glsl"
#include "../Common/Entities.glsl"
#include "../Common/Materials.glsl"
#include "../Common/Uniforms.glsl"
#include "../Common/Vertex.glsl"
#include "../Common/VertexSkinning.glsl"
 
// Outputs
out float _Displacement;
out vec4 vertexWorldPosition;
out vec4 vertexCameraPosition;
out vec4 TexCoords;
out vec3 emissioncolor;
out vec4 color;
out mat3 TBN;
out vec2 MaterialWeights;
flat out vec3 EntityTerrainBlending;
flat out uint EntityFlags;
flat out uint EntityIndex;
out float LightmapIndex;

void main()
{
	_Displacement = VertexDisplacement;
	
    UnpackedEntity entity = UnpackEntity(EntityID);
    mat4 mat = entity.matrix;    
	EntityFlags = entity.flags;
    EntityIndex = EntityID;
	EntityTerrainBlending = entity.terrainblend;
	
	MaterialWeights[0] = VertexMaterialWeights[ MaterialSlots[0] ];
	MaterialWeights[1] = VertexMaterialWeights[ MaterialSlots[1] ];

	emissioncolor = entity.emission;

    TexCoords.xy = VertexTexCoords;
	TexCoords.zw = VertexLightmapCoords;
	TexCoords.xy *= entity.texturescale;
    TexCoords.xy += entity.textureoffset;
    
	Material material;
	UnpackMaterial(uint(MaterialIndex[0]), material);
	
	TexCoords.xyz += material.texturescroll.xyz * (float(CurrentTime) / 1000.0);	

	//_Displacement *= (scale.x + scale.y + scale.z) * 0.333333;
	
	color = VertexColor;
	
	//if ((TextureFlags & TEXTUREFLAGS_LIGHTMAP) != 0)
    {
		LightmapIndex = VertexColor.a * 255.0;
		color.a = 1.0;
	}
	
	vec4 position = vec4(VertexPosition, 1.0);
	
	/*
	//----------------------------------------------------------------
	// Unique vertex color and material weights
	//----------------------------------------------------------------
	
	if (BaseUniqueVertexOffset != 0u)
	{
		uint offset = ExtractUniqueVertexDataID();
		if (offset != 0u)
		{
			uvec2 vertexdata = uniquevertexdata[offset];
			float m = float(Alpha(vertexdata.y)) * 4.0 / 255.0;
			color.r *= float(Red(vertexdata.x)) * m / 255.0;
			color.g *= float(Green(vertexdata.x)) * m / 255.0;
			color.b *= float(Blue(vertexdata.x)) * m / 255.0;
			color.a *= float(Alpha(vertexdata.x)) / 255.0;
		}
	}
	*/
	
	//----------------------------------------------------------------
	// Vertex Skinning
	//----------------------------------------------------------------
	
	if ((RenderFlags & RENDERFLAGS_MESHSKINNING) != 0u)	
	{
		float sumweights = 0.0;
		vec4 animposition = vec4(0.0);
		vec3 animnormal = vec3(0.0);
		vec3 animtangent = vec3(0.0);
		vec3 animbitangent = vec3(0.0);
		mat4 animmatrix = mat4(0.0);
		mat3 animnormalmatrix = mat3(0.0);
		for (int n = 0; n < 4; ++n)
		{
			if (VertexBoneWeights[n] == 0.0) break;
			animmatrix = GetBoneMatrix(entity.skeletonID, VertexBoneIndices[n], RenderTween);			
			animposition += animmatrix * position * VertexBoneWeights[n];			
			animnormal += mat3(animmatrix) * VertexNormal * VertexBoneWeights[n];	
			animtangent += mat3(animmatrix) * VertexNormal * VertexBoneWeights[n];	
			animbitangent += mat3(animmatrix) * VertexNormal * VertexBoneWeights[n];	
			sumweights += VertexBoneWeights[n];
		}
		if (sumweights > 0.0)
		{
			position.xyz = animposition.xyz / sumweights;
			VertexNormal = animnormal / sumweights;
			VertexTangent = animtangent / sumweights;
			VertexBitangent = animbitangent / sumweights;
		}
	}
	
	//----------------------------------------------------------------
	
	//----------------------------------------------------------------
	
    mat3 nmat;
	vec3 scale;
	scale.x = length(mat[0].xyz);
	scale.y = length(mat[1].xyz);
	scale.z = length(mat[2].xyz);
	nmat[0] = mat[0].xyz / scale.x;
	nmat[1] = mat[1].xyz / scale.y;
	nmat[2] = mat[2].xyz / scale.z;
    TBN[0] = nmat * VertexTangent;
    TBN[1] = nmat * VertexBitangent;
    TBN[2] = nmat * VertexNormal;
	
    vertexWorldPosition = mat * position;
	
	// User-defined mesh effect
#ifdef USERMESHEFFECT
	ApplyUserMeshEffect(mat, vertexWorldPosition.xyz, TBN[2], TexCoords, color);
#endif
	
	color *= entity.color;
	
    //vertexCameraPosition = InverseCameraMatrix * vertexWorldPosition;
	gl_Position = CameraProjectionMatrix * vertexWorldPosition;

	if (RenderMode == RENDERMODE_UVCHANNEL0 || RenderMode == RENDERMODE_UVCHANNEL1)
	{
		vec2 tc = TexCoords.xy;
		if (RenderMode == RENDERMODE_UVCHANNEL1) tc = TexCoords.zw;
		if (tc.x > 1.0 || tc.x < 0.0) tc.x = mod(tc.x, 1.0);
		if (tc.y > 1.0 || tc.y < 0.0) tc.y = mod(tc.y, 1.0);
		tc.y = 1.0 - tc.y;
		vec4 pos = vec4(tc, 0.0, 1.0);
		float aspect = BufferSize.y / BufferSize.x;
		
		mat4 orthomatrix = mat4(0.0f);		
		orthomatrix[0][0] = 2.0f * aspect;
		orthomatrix[1][1] = 2.0f;
		orthomatrix[2][2] = -1.0f;
		orthomatrix[3][0] = -1.0f * aspect;
		orthomatrix[3][1] = -1.0f;
		orthomatrix[3][3] = 1.0f;
		gl_Position = orthomatrix * pos;
	}
}