// Purpose-built reader for the Chaochi exchange *master* GLB, not a general glTF plug-in.
// The binary vertex contract lives in twins/chaochi/exchange.py (WindWorld).
using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using System.Runtime.Serialization.Json;
using System.Text;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEditor;

namespace Chaochi.Editor
{
    public sealed class ChaochiGlb : IDisposable
    {
#pragma warning disable 0649
        public class Document
        {
            public View[] bufferViews;
            public Accessor[] accessors;
            public SourceMaterial[] materials;
            public SourceMesh[] meshes;
            public SourceImage[] images;
            public SourceTexture[] textures;
            public CameraRecord[] cameras;
            public Node[] nodes;
        }
        public class View { public int byteOffset, byteLength, byteStride; }
        public class Accessor { public int bufferView, byteOffset, count, componentType; public string type; }
        public class Attributes { public int POSITION, NORMAL; public int? COLOR_0, TEXCOORD_0; }
        public class Primitive { public Attributes attributes; public int indices, material; }
        public class SourceMesh { public string name; public Primitive[] primitives; }
        public class SourceTexture { public int source; }
        public class SourceImage { public int bufferView; public string mimeType, name; }
        public class TextureIndex { public int index; }
        public class PBR { public TextureIndex baseColorTexture; public float roughnessFactor, metallicFactor; }
        public class SourceMaterial { public string name; public PBR pbrMetallicRoughness; public Surface extras; }
        public class Surface { public int surfaceId; }
        public class Lens { public float yfov, znear, zfar; }
        public class CameraRecord { public string name; public Lens perspective; }
        public class Metadata { public string stationId, stationName, sourceName, archiveAt; public double longitude, latitude; }
        public class Node
        {
            public string name;
            public int? mesh, camera;
            public int[] children;
            public float[] translation, rotation;
            public Metadata extras;
        }
#pragma warning restore 0649
        public readonly Document doc;
        readonly BinaryReader reader;
        readonly long bin;
        public ChaochiGlb(string file)
        {
            reader = new BinaryReader(File.OpenRead(file));
            try
            {
                Require(reader.ReadUInt32() == 0x46546c67 && reader.ReadInt32() == 2 &&
                        reader.ReadInt32() == reader.BaseStream.Length, "需要完整的 glTF 2.0 二进制文件");
                int size = reader.ReadInt32();
                Require(size > 0 && size < 4000000 && reader.ReadUInt32() == 0x4e4f534a, "GLB JSON");
                using (var json = new MemoryStream(reader.ReadBytes(size)))
                    doc = (Document)new DataContractJsonSerializer(typeof(Document)).ReadObject(json);
                int length = reader.ReadInt32();
                Require(reader.ReadUInt32() == 0x004e4942, "GLB BIN");
                bin = reader.BaseStream.Position;
                Require(bin + length == reader.BaseStream.Length, "GLB BIN 长度异常");
                Require(doc.cameras.Length == 29 && doc.meshes.Length == 27 && doc.images.Length == 14 &&
                        doc.nodes.Count(n => n.name.StartsWith("Station_")) == 7, "请选择《潮尺》全域 chaochi.glb");
                foreach (var v in doc.bufferViews)
                    Require(v.byteOffset >= 0 && v.byteLength > 0 && (long)v.byteOffset + v.byteLength <= length, "缓冲区越界");
                foreach (var name in doc.images.Select(a=>a.name).Concat(doc.materials.Select(a=>a.name)).Concat(doc.meshes.Select(a=>a.name)))
                    Require(!string.IsNullOrEmpty(name) && name.All(c=>char.IsLetterOrDigit(c)||c=='_'), "资源名称无效");
            }
            catch { reader.Dispose(); throw; }
        }
        public void Dispose() => reader.Dispose();
        public static void Require(bool ok, string message)
        {
            if (!ok) throw new InvalidDataException(message);
        }

        // Invert Z for position and normal, mirror each triangle once and invert V for the PNG origin.
        // Keep the source colours linear in mesh storage. Do the display transform in the surface shader.
        Mesh ReadMesh(SourceMesh source)
        {
            int count = source.primitives.Sum(p=>doc.accessors[p.attributes.POSITION].count);
            Require(count > 0 && count < 4000000, "顶点数异常");
            var pos = new Vector3[count];
            var normals = new Vector3[count];
            var colors = new Color[count];
            bool textured = source.primitives.Any(p=>p.attributes.TEXCOORD_0.HasValue);
            var uv = textured ? new Vector2[count] : null;
            var triangles = new List<int[]>();
            int start = 0;
            foreach (var part in source.primitives)
            {
                var a = part.attributes;
                var p = doc.accessors[a.POSITION];
                var n = doc.accessors[a.NORMAL];
                var ch = doc.accessors[(a.TEXCOORD_0 ?? a.COLOR_0).Value];
                var v = doc.bufferViews[p.bufferView];
                Require(v.byteStride == 32 && v.byteLength == 32L*p.count && p.byteOffset == 0 &&
                        n.byteOffset == 12 && ch.byteOffset == 24 && n.bufferView == p.bufferView && ch.bufferView == p.bufferView &&
                        p.componentType == 5126 && n.componentType == 5126 &&
                        (a.TEXCOORD_0.HasValue ? ch.type=="VEC2" && ch.componentType==5126 : ch.type=="VEC4" && ch.componentType==5123),
                        "顶点布局不匹配 " + source.name);
                reader.BaseStream.Position = bin + v.byteOffset;
                for (int j=start; j<start+p.count; ++j)
                {
                    pos[j] = new Vector3(reader.ReadSingle(),reader.ReadSingle(),-reader.ReadSingle());
                    normals[j] = new Vector3(reader.ReadSingle(),reader.ReadSingle(),-reader.ReadSingle());
                    if (a.TEXCOORD_0.HasValue)
                    {
                        uv[j] = new Vector2(reader.ReadSingle(),1f-reader.ReadSingle());
                        colors[j] = Color.white;
                    }
                    else
                    {
                        const float u = 1f / 65535;
                        colors[j] = new Color(reader.ReadUInt16()*u, reader.ReadUInt16()*u, reader.ReadUInt16()*u, reader.ReadUInt16()*u);
                    }
                }
                var idx = doc.accessors[part.indices];
                var iv = doc.bufferViews[idx.bufferView];
                Require(idx.type=="SCALAR" && idx.componentType==5125 && idx.count%3==0 && iv.byteLength==idx.count*4L, "索引布局异常");
                reader.BaseStream.Position = bin + iv.byteOffset;
                var t = new int[idx.count];
                for (int k=0;k<t.Length;k+=3)
                {
                    int x=reader.ReadInt32(), y=reader.ReadInt32(), z=reader.ReadInt32();
                    Require((uint)x<p.count && (uint)y<p.count && (uint)z<p.count,"三角形索引越界");
                    t[k]=start+x; t[k+1]=start+z; t[k+2]=start+y;
                }
                triangles.Add(t);
                start += p.count;
            }
            var mesh = new Mesh { name=source.name, indexFormat=count>65535 ? IndexFormat.UInt32 : IndexFormat.UInt16 };
            mesh.vertices=pos; mesh.normals=normals; mesh.colors=colors;
            if (textured) mesh.uv=uv;
            mesh.subMeshCount=triangles.Count;
            for (int i=0; i<triangles.Count; ++i) mesh.SetTriangles(triangles[i],i,false);
            mesh.RecalculateBounds();
            return mesh;
        }

        public Camera[] CreateHierarchy(Transform world, string folder)
        {
            var surface = Shader.Find("Chaochi/Harbour");
            Require(surface && surface.isSupported && !ShaderUtil.ShaderHasError(surface), "Harbour shader 未就绪");
            foreach (string dir in new[]{"Textures","Materials","Meshes"}) AssetDatabase.CreateFolder(folder,dir);
            var maps = doc.images.Select(image =>
            {
                var view=doc.bufferViews[image.bufferView];
                Require(image.mimeType=="image/png","仅支持内嵌 PNG");
                reader.BaseStream.Position=bin+view.byteOffset;
                string path=folder+"/Textures/"+image.name+".png";
                File.WriteAllBytes(path,reader.ReadBytes(view.byteLength));
                AssetDatabase.ImportAsset(path,ImportAssetOptions.ForceSynchronousImport);
                var importer=(TextureImporter)AssetImporter.GetAtPath(path);
                importer.textureCompression=TextureImporterCompression.Uncompressed;
                importer.wrapMode=TextureWrapMode.Clamp;
                importer.npotScale=TextureImporterNPOTScale.None;
                importer.mipmapEnabled=false;
                importer.sRGBTexture=true;
                importer.SaveAndReimport();
                return AssetDatabase.LoadAssetAtPath<Texture2D>(path);
            }).ToArray();
            var materials = doc.materials.Select(src=>
            {
                var mat=new Material(surface){name=src.name};
                var pbr=src.pbrMetallicRoughness;
                mat.SetFloat("_Surface",src.extras.surfaceId);
                mat.SetFloat("_Roughness",pbr.roughnessFactor);
                mat.SetFloat("_Metal",pbr.metallicFactor);
                if (pbr.baseColorTexture!=null) mat.mainTexture=maps[doc.textures[pbr.baseColorTexture.index].source];
                AssetDatabase.CreateAsset(mat,folder+"/Materials/"+src.name+".mat");
                return mat;
            }).ToArray();
            var meshes = doc.meshes.Select(src=>
            {
                var m=ReadMesh(src);
                AssetDatabase.CreateAsset(m,folder+"/Meshes/"+src.name+".asset");
                return m;
            }).ToArray();
            var nodes=doc.nodes.Select(n=>new GameObject(n.name).transform).ToArray();
            var cameras=new Camera[doc.cameras.Length];
            foreach (var t in nodes) t.SetParent(world,false);
            for(int i=0;i<nodes.Length;i++)
            {
                var src=doc.nodes[i]; var t=nodes[i];
                if (src.children!=null) foreach (var index in src.children) nodes[index].SetParent(t,false);
                if (src.translation!=null)
                {
                    var v=src.translation; t.localPosition=new Vector3(v[0],v[1],-v[2]);
                }
                if (src.rotation!=null)
                {
                    var q=src.rotation; t.localRotation=new Quaternion(-q[0],-q[1],q[2],q[3]).normalized;
                }
                if (src.mesh.HasValue)
                {
                    int m=src.mesh.Value;
                    t.gameObject.AddComponent<MeshFilter>().sharedMesh=meshes[m];
                    var r=t.gameObject.AddComponent<MeshRenderer>();
                    r.sharedMaterials=doc.meshes[m].primitives.Select(p=>materials[p.material]).ToArray();
                    if (src.name.StartsWith("Level_") || src.name=="Backdrop" || src.name.StartsWith("Reading_"))
                        r.shadowCastingMode=ShadowCastingMode.Off;
                    else r.shadowCastingMode=ShadowCastingMode.TwoSided;
                    r.lightProbeUsage=LightProbeUsage.Off;
                    r.reflectionProbeUsage=ReflectionProbeUsage.Off;
                }
                if (!src.camera.HasValue) continue;
                int id=src.camera.Value;
                var cam=cameras[id]=t.gameObject.AddComponent<Camera>();
                var lens=doc.cameras[id].perspective;
                cam.enabled=false;
                cam.fieldOfView=lens.yfov*Mathf.Rad2Deg;
                cam.nearClipPlane=lens.znear;
                cam.farClipPlane=lens.zfar;
                cam.useOcclusionCulling=false;
            }
            return cameras;
        }
    }
}
