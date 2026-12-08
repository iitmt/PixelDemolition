using System;
using System.IO;
using System.Linq;
using System.Collections.Generic;
using CodeWalker.GameFiles;

public static class CwTool
{
    public static RpfManager RM;

    public static void Init(string gta)
    {
        GTA5Keys.LoadFromPath(gta, null);
        RM = new RpfManager();
        RM.Init(gta, s => { }, s => Console.WriteLine("ERR " + s), false, true);
        JenkIndex.Ensure("ch3_08_dam_mp003");
    }

    static IEnumerable<RpfFileEntry> Entries(string ext, string filter)
    {
        foreach (var rpf in RM.AllRpfs)
        {
            if (rpf.AllEntries == null) continue;
            foreach (var e in rpf.AllEntries)
            {
                var fe = e as RpfFileEntry;
                if (fe == null) continue;
                if (!fe.NameLower.EndsWith(ext)) continue;
                if (filter != null && !fe.Path.ToLowerInvariant().Contains(filter)) continue;
                yield return fe;
            }
        }
    }

    static string N(MetaHash h)
    {
        var s = JenkIndex.TryGetString(h.Hash);
        return string.IsNullOrEmpty(s) ? ("0x" + h.Hash.ToString("X8")) : s;
    }

    public static void DumpYmaps(string filter, string nameMatch)
    {
        foreach (var fe in Entries(".ymap", filter))
        {
            YmapFile y = new YmapFile();
            try { y.Load(fe.File.ExtractFile(fe), fe); } catch (Exception ex) { Console.WriteLine("FAIL " + fe.Path + " " + ex.Message); continue; }
            if (y.AllEntities == null) continue;
            var ents = y.AllEntities;
            for (int i = 0; i < ents.Length; i++)
            {
                var ent = ents[i];
                var nm = N(ent._CEntityDef.archetypeName);
                if (!nm.Contains(nameMatch)) continue;
                var d = ent._CEntityDef;
                Console.WriteLine(string.Format("{0} | [{1}] {2} pos=({3:F3},{4:F3},{5:F3}) rot=({6:F4},{7:F4},{8:F4},{9:F4}) lodDist={10} parentIdx={11} lodLevel={12} flags={13} childLod={14} numChildren={15}",
                    fe.Path, i, nm, d.position.X, d.position.Y, d.position.Z, d.rotation.X, d.rotation.Y, d.rotation.Z, d.rotation.W, d.lodDist, d.parentIndex, d.lodLevel, d.flags, d.childLodDist, d.numChildren));
            }
        }
    }

    public static void DumpNear(float x, float y, float r)
    {
        foreach (var fe in Entries(".ymap", null))
        {
            YmapFile ym = new YmapFile();
            try { ym.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            var ents = ym.AllEntities;
            if (ents == null) continue;
            for (int i = 0; i < ents.Length; i++)
            {
                var d = ents[i]._CEntityDef;
                float dx = d.position.X - x, dy = d.position.Y - y;
                if (dx * dx + dy * dy > r * r) continue;
                Console.WriteLine(string.Format("{0} | [{1}] {2} pos=({3:F3},{4:F3},{5:F3}) rot=({6:F4},{7:F4},{8:F4},{9:F4}) lodDist={10} lodLevel={11} parent={12}",
                    fe.Path, i, N(d.archetypeName), d.position.X, d.position.Y, d.position.Z, d.rotation.X, d.rotation.Y, d.rotation.Z, d.rotation.W, d.lodDist, d.lodLevel, d.parentIndex));
            }
        }
    }

    public static void DumpYmapAround(string path, float x, float y, float r)
    {
        var fe = RM.GetEntry(path) as RpfFileEntry;
        YmapFile ym = new YmapFile();
        ym.Load(fe.File.ExtractFile(fe), fe);
        Console.WriteLine("parent=" + N(ym._CMapData.parent) + " flags=" + ym._CMapData.flags + " contentFlags=" + ym._CMapData.contentFlags);
        var ents = ym.AllEntities ?? new YmapEntityDef[0];
        for (int i = 0; i < ents.Length; i++)
        {
            var d = ents[i]._CEntityDef;
            float dx = d.position.X - x, dy = d.position.Y - y;
            if (dx * dx + dy * dy > r * r) continue;
            Console.WriteLine(string.Format("[{0}] {1} pos=({2:F2},{3:F2},{4:F2}) lodDist={5} parent={6} lodLevel={7}", i, N(d.archetypeName), d.position.X, d.position.Y, d.position.Z, d.lodDist, d.parentIndex, d.lodLevel));
        }
    }

    public static void FindArchetype(string name)
    {
        uint h = JenkHash.GenHash(name);
        foreach (var fe in Entries(".ytyp", null))
        {
            YtypFile y = new YtypFile();
            try { y.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            if (y.AllArchetypes == null) continue;
            foreach (var a in y.AllArchetypes)
            {
                if (a.Hash.Hash == h)
                {
                    var b = a._BaseArchetypeDef;
                    Console.WriteLine(string.Format("{0} | {1} txd={2} drawDict={3} physDict={4} lodDist={5} bbMin=({6:F3},{7:F3},{8:F3}) bbMax=({9:F3},{10:F3},{11:F3}) center=({12:F3},{13:F3},{14:F3}) radius={15} flags={16} assetType={17}",
                        fe.Path, name, N(b.textureDictionary), N(b.drawableDictionary), N(b.physicsDictionary), b.lodDist,
                        b.bbMin.X, b.bbMin.Y, b.bbMin.Z, b.bbMax.X, b.bbMax.Y, b.bbMax.Z, b.bsCentre.X, b.bsCentre.Y, b.bsCentre.Z, b.bsRadius, b.flags, b.assetType));
                }
            }
        }
    }

    public static void SearchArchetypes(string pattern)
    {
        var rx = new System.Text.RegularExpressions.Regex(pattern, System.Text.RegularExpressions.RegexOptions.IgnoreCase);
        var seen = new HashSet<string>();
        foreach (var fe in Entries(".ytyp", null))
        {
            YtypFile y = new YtypFile();
            try { y.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            if (y.AllArchetypes == null) continue;
            foreach (var a in y.AllArchetypes)
            {
                var b = a._BaseArchetypeDef;
                var nm = N(b.name);
                if (!rx.IsMatch(nm) || !seen.Add(nm)) continue;
                var s = b.bbMax - b.bbMin;
                Console.WriteLine(string.Format("{0,-44} size=({1:F2},{2:F2},{3:F2}) txd={4} | {5}", nm, s.X, s.Y, s.Z, N(b.textureDictionary), fe.Path));
            }
        }
    }

    public static void Extract(string path, string outDir)
    {
        var fe = RM.GetEntry(path) as RpfFileEntry;
        if (fe == null) { Console.WriteLine("MISSING " + path); return; }
        byte[] data = fe.File.ExtractFile(fe);
        if (fe is RpfResourceFileEntry)
        {
            var rfe = (RpfResourceFileEntry)fe;
            data = ResourceBuilder.Compress(data);
            data = ResourceBuilder.AddResourceHeader(rfe, data);
        }
        Directory.CreateDirectory(outDir);
        File.WriteAllBytes(Path.Combine(outDir, fe.Name), data);
        Console.WriteLine("OK " + fe.Name + " " + data.Length);
    }

    public static void FindYbnOverlap(string filter, float x0, float y0, float z0, float x1, float y1, float z1)
    {
        foreach (var fe in Entries(".ybn", filter))
        {
            var y = new YbnFile();
            try { y.Load(fe.File.ExtractFile(fe), fe); } catch (Exception ex) { Console.WriteLine("FAIL " + fe.Path + " " + ex.Message); continue; }
            var b = y.Bounds;
            if (b == null) continue;
            var mn = b.BoxMin; var mx = b.BoxMax;
            bool ov = mn.X <= x1 && mx.X >= x0 && mn.Y <= y1 && mx.Y >= y0 && mn.Z <= z1 && mx.Z >= z0;
            if (ov) Console.WriteLine(fe.Path + " min=" + mn + " max=" + mx);
        }
    }

    public static void ScanShader(string filter, string sub)
    {
        foreach (var fe in Entries(".ydr", filter))
        {
            try
            {
                var y = new YdrFile();
                y.Load(fe.File.ExtractFile(fe), fe);
                var d = y.Drawable;
                if (d == null || d.ShaderGroup == null) continue;
                foreach (var sh in d.ShaderGroup.Shaders.data_items)
                {
                    var n = N(sh.Name);
                    if (n.Contains(sub)) { Console.WriteLine(fe.Path + " | " + n + " | bb " + d.BoundingBoxMin + " " + d.BoundingBoxMax); break; }
                }
            }
            catch (Exception) { }
        }
    }

    public static void DumpYdr(string file)
    {
        var y = new YdrFile();
        var data = File.ReadAllBytes(file);
        y.Load(data);
        var d = y.Drawable;
        Console.WriteLine("BB " + d.BoundingBoxMin + " " + d.BoundingBoxMax + " center " + d.BoundingCenter + " r " + d.BoundingSphereRadius);
        Console.WriteLine("Bound: " + (d.Bound != null ? d.Bound.Type.ToString() : "none"));
        var td = d.ShaderGroup != null ? d.ShaderGroup.TextureDictionary : null;
        Console.WriteLine("Embedded textures: " + (td != null && td.Textures != null ? td.Textures.data_items.Length : 0));
        if (td != null && td.Textures != null) foreach (var t in td.Textures.data_items) Console.WriteLine("  emb " + t.Name + " " + t.Width + "x" + t.Height + " " + t.Format);
        int si = 0;
        foreach (var s in d.ShaderGroup.Shaders.data_items)
        {
            var line = "shader " + si + " " + s.Name + " " + s.FileName;
            if (s.ParametersList != null)
            {
                for (int i = 0; i < s.ParametersList.Parameters.Length; i++)
                {
                    var p = s.ParametersList.Parameters[i];
                    var tex = p.Data as TextureBase;
                    if (tex != null) line += " | " + s.ParametersList.Hashes[i] + "=" + tex.Name;
                }
            }
            Console.WriteLine(line);
            si++;
        }
        var lods = new[] { d.DrawableModels.High, d.DrawableModels.Med, d.DrawableModels.Low, d.DrawableModels.VLow };
        string[] ln = { "High", "Med", "Low", "VLow" };
        for (int l = 0; l < 4; l++)
        {
            if (lods[l] == null) continue;
            foreach (var m in lods[l])
            {
                foreach (var g in m.Geometries)
                    Console.WriteLine(ln[l] + " geom shader=" + g.ShaderID + " verts=" + g.VerticesCount + " idx=" + g.IndicesCount + " bb=" + g.AABB.Min + " " + g.AABB.Max);
            }
        }
        Console.WriteLine("LodDists " + d.LodDistHigh + " " + d.LodDistMed + " " + d.LodDistLow + " " + d.LodDistVlow);
    }

    public static void ToXml(string file, string outDir)
    {
        Directory.CreateDirectory(outDir);
        var data = File.ReadAllBytes(file);
        string fname;
        var entry = RpfFile.CreateResourceFileEntry(ref data, 0);
        data = ResourceBuilder.Decompress(data);
        entry.Name = Path.GetFileName(file);
        entry.NameLower = entry.Name.ToLowerInvariant();
        string xml = MetaXml.GetXml(entry, data, out fname, outDir);
        File.WriteAllText(Path.Combine(outDir, fname), xml);
        Console.WriteLine("XML " + fname + " " + xml.Length);
    }

    public static void FromXml(string xmlFile, string outDir)
    {
        var doc = new System.Xml.XmlDocument();
        doc.Load(xmlFile);
        string name = Path.GetFileName(xmlFile);
        string trimmed = name.EndsWith(".xml") ? name.Substring(0, name.Length - 4) : name;
        int trimLen;
        var fmt = XmlMeta.GetXMLFormat(name.ToLowerInvariant(), out trimLen);
        byte[] data = XmlMeta.GetData(doc, fmt, Path.GetDirectoryName(xmlFile));
        if (data == null) { Console.WriteLine("FAILXML " + name); return; }
        Directory.CreateDirectory(outDir);
        File.WriteAllBytes(Path.Combine(outDir, trimmed), data);
        Console.WriteLine("BIN " + trimmed + " " + data.Length);
    }

    public static void FindTextures(string[] names, string pathFilter)
    {
        var want = new HashSet<string>(names.Select(n => n.ToLowerInvariant()));
        var found = new Dictionary<string, string>();
        foreach (var rpf in RM.AllRpfs)
        {
            if (rpf.AllEntries == null) continue;
            foreach (var en in rpf.AllEntries)
            {
                if (!en.NameLower.EndsWith(".ytd")) continue;
                if (!string.IsNullOrEmpty(pathFilter) && !en.Path.ToLowerInvariant().Contains(pathFilter)) continue;
                var fe = en as RpfFileEntry;
                if (fe == null) continue;
                YtdFile y = null;
                try { y = RM.GetFile<YtdFile>(fe); } catch { continue; }
                if (y == null || y.TextureDict == null || y.TextureDict.Textures == null) continue;
                foreach (var t in y.TextureDict.Textures.data_items)
                {
                    var n = t.Name.ToLowerInvariant();
                    if (want.Contains(n) && !found.ContainsKey(n)) found[n] = en.Path;
                }
            }
        }
        foreach (var g in found.GroupBy(k => k.Value)) Console.WriteLine("TXD " + g.Key + " : " + string.Join(",", g.Select(k => k.Key)));
        foreach (var n in want) if (!found.ContainsKey(n)) Console.WriteLine("MISSING " + n);
    }

    public static void GtxdChain(string[] names)
    {
        var parents = new Dictionary<string, string>();
        foreach (var rpf in RM.AllRpfs)
        {
            if (rpf.AllEntries == null) continue;
            foreach (var en in rpf.AllEntries)
            {
                var fe = en as RpfFileEntry;
                if (fe == null || !fe.NameLower.StartsWith("gtxd")) continue;
                try
                {
                    if (fe.NameLower.EndsWith(".ymt"))
                    {
                        var y = RM.GetFile<YmtFile>(fe);
                        if (y != null && y.CMapParentTxds != null)
                            foreach (var kv in y.CMapParentTxds) parents[kv.Key.ToLowerInvariant()] = kv.Value.ToLowerInvariant();
                    }
                    else if (fe.NameLower.EndsWith(".meta"))
                    {
                        var data = rpf.ExtractFile(fe);
                        var doc = System.Xml.Linq.XDocument.Parse(System.Text.Encoding.UTF8.GetString(data).TrimStart('﻿'));
                        foreach (var it in doc.Descendants("Item"))
                        {
                            var p = it.Element("parent"); var c = it.Element("child");
                            if (p != null && c != null) parents[c.Value.Trim().ToLowerInvariant()] = p.Value.Trim().ToLowerInvariant();
                        }
                    }
                }
                catch (Exception ex) { Console.WriteLine("ERR " + fe.Path + " " + ex.Message); }
            }
        }
        Console.WriteLine("RELATIONS " + parents.Count);
        foreach (var n in names)
        {
            var chain = new List<string> { n.ToLowerInvariant() };
            string cur = chain[0], p2;
            while (parents.TryGetValue(cur, out p2) && !chain.Contains(p2)) { chain.Add(p2); cur = p2; }
            Console.WriteLine("CHAIN " + string.Join(" > ", chain));
        }
    }

    public static void CoverPoint(string filter, float px, float py, float pz, float pad)
    {
        var arch = new Dictionary<uint, Tuple<SharpDX.Vector3, SharpDX.Vector3>>();
        foreach (var fe in Entries(".ytyp", null))
        {
            YtypFile y = new YtypFile();
            try { y.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            if (y.AllArchetypes == null) continue;
            foreach (var a in y.AllArchetypes)
                arch[a.Hash.Hash] = Tuple.Create(a._BaseArchetypeDef.bbMin, a._BaseArchetypeDef.bbMax);
        }
        var p = new SharpDX.Vector3(px, py, pz);
        foreach (var fe in Entries(".ymap", filter))
        {
            YmapFile ym = new YmapFile();
            try { ym.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            var ents = ym.AllEntities;
            if (ents == null) continue;
            for (int i = 0; i < ents.Length; i++)
            {
                var d = ents[i]._CEntityDef;
                Tuple<SharpDX.Vector3, SharpDX.Vector3> bb;
                if (!arch.TryGetValue(d.archetypeName.Hash, out bb)) continue;
                var q = new SharpDX.Quaternion(d.rotation.X, d.rotation.Y, d.rotation.Z, d.rotation.W);
                bool hit = false;
                foreach (var qq in new[] { q, SharpDX.Quaternion.Conjugate(q) })
                {
                    var inv = SharpDX.Quaternion.Conjugate(qq);
                    var local = SharpDX.Vector3.Transform(p - d.position, inv);
                    var sc = new SharpDX.Vector3(d.scaleXY, d.scaleXY, d.scaleZ);
                    local = new SharpDX.Vector3(local.X / sc.X, local.Y / sc.Y, local.Z / sc.Z);
                    if (local.X >= bb.Item1.X - pad && local.X <= bb.Item2.X + pad && local.Y >= bb.Item1.Y - pad && local.Y <= bb.Item2.Y + pad && local.Z >= bb.Item1.Z - pad && local.Z <= bb.Item2.Z + pad) hit = true;
                }
                if (!hit) continue;
                Console.WriteLine(string.Format("{0} | {1} pos=({2:F3},{3:F3},{4:F3}) lod={5} bb=({6:F1},{7:F1},{8:F1})..({9:F1},{10:F1},{11:F1})", fe.Path, N(d.archetypeName), d.position.X, d.position.Y, d.position.Z, d.lodLevel, bb.Item1.X, bb.Item1.Y, bb.Item1.Z, bb.Item2.X, bb.Item2.Y, bb.Item2.Z));
            }
        }
    }

    public static void ListRpf(string rpfPath, string notExt)
    {
        foreach (var rpf in RM.AllRpfs)
        {
            if (!rpf.Path.ToLowerInvariant().EndsWith(rpfPath.ToLowerInvariant())) continue;
            foreach (var en in rpf.AllEntries)
            {
                var fe = en as RpfFileEntry;
                if (fe == null) continue;
                bool skip = false;
                foreach (var x in notExt.Split(',')) if (fe.NameLower.EndsWith(x)) skip = true;
                if (skip) continue;
                Console.WriteLine("ENTRY " + fe.Path + " hash=0x" + JenkHash.GenHash(Path.GetFileNameWithoutExtension(fe.NameLower)).ToString("X8"));
            }
        }
    }

    public static void FindHashFile(uint h)
    {
        foreach (var rpf in RM.AllRpfs)
        {
            if (rpf.AllEntries == null) continue;
            foreach (var en in rpf.AllEntries)
            {
                var fe = en as RpfFileEntry;
                if (fe == null) continue;
                var n = fe.NameLower;
                var dot = n.LastIndexOf('.');
                if (dot > 0) n = n.Substring(0, dot);
                if (JenkHash.GenHash(n) == h || fe.ShortNameHash == h) Console.WriteLine("FILE " + fe.Path);
            }
        }
    }

    public static void FindFiles(string[] names)
    {
        var want = new HashSet<string>(names.Select(n => n.ToLowerInvariant()));
        foreach (var rpf in RM.AllRpfs)
        {
            if (rpf.AllEntries == null) continue;
            foreach (var en in rpf.AllEntries)
            {
                var fe = en as RpfFileEntry;
                if (fe == null) continue;
                if (want.Contains(fe.NameLower)) Console.WriteLine("PATH " + fe.Path);
            }
        }
    }

    public static void FindYtdPaths(string[] names)
    {
        var want = new HashSet<string>(names.Select(n => n.ToLowerInvariant() + ".ytd"));
        foreach (var fe in Entries(".ytd", null)) if (want.Contains(fe.NameLower)) Console.WriteLine("PATH " + fe.Path);
    }

    public static void BuildYtdFromRpf(string outFile, string[] localYtds, string[] rpfYtds)
    {
        BuildYtdAll(outFile, new string[0], localYtds, rpfYtds, new string[0]);
    }

    public static void BuildYtdAll(string outFile, string[] ydrFiles, string[] localYtds, string[] rpfYtds, string[] only)
    {
        var keep = new HashSet<string>(only.Select(n => n.ToLowerInvariant()));
        var map = new Dictionary<string, Texture>();
        RpfResourceFileEntry e;
        foreach (var yf in ydrFiles)
        {
            var ydr = new YdrFile();
            ydr.Load(ReadRes(yf, out e), e);
            var emb = ydr.Drawable.ShaderGroup.TextureDictionary;
            if (emb != null && emb.Textures != null)
                foreach (var t in emb.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
        }
        foreach (var path in localYtds)
        {
            var y = new YtdFile();
            y.Load(ReadRes(path, out e), e);
            foreach (var t in y.TextureDict.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
        }
        foreach (var p in rpfYtds)
        {
            var fe = RM.GetEntry(p) as RpfFileEntry;
            if (fe == null) { Console.WriteLine("ERR no entry " + p); continue; }
            var y = RM.GetFile<YtdFile>(fe);
            foreach (var t in y.TextureDict.Textures.data_items)
            {
                var k = t.Name.ToLowerInvariant();
                if (keep.Count > 0 && !keep.Contains(k)) continue;
                if (!map.ContainsKey(k)) map[k] = t;
            }
        }
        if (keep.Count > 0)
        {
            map = map.Where(kv => keep.Contains(kv.Key)).ToDictionary(kv => kv.Key, kv => kv.Value);
            foreach (var n in keep) if (!map.ContainsKey(n)) Console.WriteLine("MISSING " + n);
        }
        var list = map.Values.OrderBy(t => t.Name.ToLowerInvariant()).ToList();
        var td = new TextureDictionary();
        td.BuildFromTextureList(list);
        var outY = new YtdFile();
        outY.TextureDict = td;
        var bytes = outY.Save();
        File.WriteAllBytes(outFile, bytes);
        Console.WriteLine("YTD " + list.Count + " textures " + bytes.Length + " bytes");
    }

    static byte[] ReadRes(string file, out RpfResourceFileEntry entry)
    {
        var data = File.ReadAllBytes(file);
        entry = RpfFile.CreateResourceFileEntry(ref data, 0);
        data = ResourceBuilder.Decompress(data);
        entry.Name = Path.GetFileName(file);
        entry.NameLower = entry.Name.ToLowerInvariant();
        return data;
    }

    public static void BuildYtd(string outFile, string ydrFile, string[] ytds)
    {
        var map = new Dictionary<string, Texture>();
        RpfResourceFileEntry e;
        var ydr = new YdrFile();
        ydr.Load(ReadRes(ydrFile, out e), e);
        var emb = ydr.Drawable.ShaderGroup.TextureDictionary;
        if (emb != null && emb.Textures != null)
            foreach (var t in emb.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
        foreach (var path in ytds)
        {
            var y = new YtdFile();
            y.Load(ReadRes(path, out e), e);
            foreach (var t in y.TextureDict.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
            Console.WriteLine("ytd " + Path.GetFileName(path) + " " + y.TextureDict.Textures.data_items.Length);
        }
        var list = map.Values.OrderBy(t => t.Name.ToLowerInvariant()).ToList();
        var td = new TextureDictionary();
        td.BuildFromTextureList(list);
        var outY = new YtdFile();
        outY.TextureDict = td;
        var bytes = outY.Save();
        File.WriteAllBytes(outFile, bytes);
        Console.WriteLine("YTD " + list.Count + " textures " + bytes.Length + " bytes");
    }

    public static void DumpYtyp(string file)
    {
        RpfResourceFileEntry e;
        var data = ReadRes(file, out e);
        var y = new YtypFile();
        y.Load(data, e);
        Console.WriteLine("ytyp archetypes=" + (y.AllArchetypes != null ? y.AllArchetypes.Length : 0));
        if (y.AllArchetypes != null) foreach (var a in y.AllArchetypes.Take(3)) { var b = a._BaseArchetypeDef; Console.WriteLine("  " + N(b.name) + " txd=" + N(b.textureDictionary) + " lod=" + b.lodDist + " bbMax=" + b.bbMax); }
    }

    class Hull { public List<SharpDX.Vector4> Planes = new List<SharpDX.Vector4>(); public SharpDX.Vector3 Min, Max; }

    static List<Hull> LoadHulls(string[] ydrs, float[] offs, SharpDX.Vector3 origin)
    {
        var hulls = new List<Hull>();
        for (int i = 0; i < ydrs.Length; i++)
        {
            RpfResourceFileEntry e;
            var y = new YdrFile();
            y.Load(ReadRes(ydrs[i], out e), e);
            var off = new SharpDX.Vector3(offs[i * 3], offs[i * 3 + 1], offs[i * 3 + 2]) + origin;
            var comp = y.Drawable.Bound as BoundComposite;
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null) continue;
                var h = new Hull();
                var pts = new List<SharpDX.Vector3>();
                for (int v = 0; v < g.Vertices.Length; v++) pts.Add(g.GetVertexPos(v) + off);
                var cen = SharpDX.Vector3.Zero; foreach (var p in pts) cen += p; cen /= pts.Count;
                h.Min = new SharpDX.Vector3(float.MaxValue); h.Max = new SharpDX.Vector3(float.MinValue);
                foreach (var p in pts) { h.Min = SharpDX.Vector3.Min(h.Min, p); h.Max = SharpDX.Vector3.Max(h.Max, p); }
                foreach (var poly in g.Polygons)
                {
                    var t = poly as BoundPolygonTriangle;
                    if (t == null) continue;
                    var a = pts[t.vertIndex1]; var b = pts[t.vertIndex2]; var cc = pts[t.vertIndex3];
                    var n = SharpDX.Vector3.Cross(b - a, cc - a);
                    if (n.Length() < 1e-6f) continue;
                    n.Normalize();
                    float d = -SharpDX.Vector3.Dot(n, a);
                    if (SharpDX.Vector3.Dot(n, cen) + d > 0) { n = -n; d = -d; }
                    h.Planes.Add(new SharpDX.Vector4(n, d));
                }
                hulls.Add(h);
            }
        }
        return hulls;
    }

    static bool InHulls(List<Hull> hulls, SharpDX.Vector3 p, float tol)
    {
        foreach (var h in hulls)
        {
            if (p.X < h.Min.X - tol || p.Y < h.Min.Y - tol || p.Z < h.Min.Z - tol || p.X > h.Max.X + tol || p.Y > h.Max.Y + tol || p.Z > h.Max.Z + tol) continue;
            bool inside = true;
            foreach (var pl in h.Planes)
            {
                if (pl.X * p.X + pl.Y * p.Y + pl.Z * p.Z + pl.W > tol) { inside = false; break; }
            }
            if (inside) return true;
        }
        return false;
    }

    public static void StripDam(string[] ybns, string[] ydrs, float[] offs, float ox, float oy, float oz, string outDir, float tol, float floorLocalZ, string objOut)
    {
        var origin = new SharpDX.Vector3(ox, oy, oz);
        var hulls = LoadHulls(ydrs, offs, origin);
        Console.WriteLine("hulls " + hulls.Count);
        Directory.CreateDirectory(outDir);
        var obj = new System.Text.StringBuilder();
        int objV = 0;
        foreach (var path in ybns)
        {
            RpfResourceFileEntry e;
            var y = new YbnFile();
            y.Load(ReadRes(path, out e), e);
            var comp = y.Bounds as BoundComposite;
            int removedTotal = 0, totalPolys = 0;
            var empties = new List<Bounds>();
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                totalPolys += g.Polygons.Length;
                var del = new List<BoundPolygon>();
                foreach (var poly in g.Polygons)
                {
                    var t = poly as BoundPolygonTriangle;
                    SharpDX.Vector3 a, b, cc;
                    if (t != null) { a = g.GetVertexPos(t.vertIndex1); b = g.GetVertexPos(t.vertIndex2); cc = g.GetVertexPos(t.vertIndex3); }
                    else
                    {
                        var vs = poly.VertexIndices;
                        if (vs == null || vs.Length == 0) continue;
                        a = g.GetVertexPos(vs[0]); b = g.GetVertexPos(vs[Math.Min(1, vs.Length - 1)]); cc = g.GetVertexPos(vs[vs.Length - 1]);
                    }
                    var cen = (a + b + cc) / 3f;
                    var n = SharpDX.Vector3.Cross(b - a, cc - a);
                    if (n.Length() > 1e-6f) n.Normalize();
                    if (cen.Z - oz < floorLocalZ && Math.Abs(n.Z) > 0.6f) continue;
                    if (a.Z - oz > 32.5f || b.Z - oz > 32.5f || cc.Z - oz > 32.5f) continue;
                    bool allIn = InHulls(hulls, cen, tol) && InHulls(hulls, a, tol * 4f) && InHulls(hulls, b, tol * 4f) && InHulls(hulls, cc, tol * 4f);
                    if (!allIn) continue;
                    del.Add(poly);
                    if (objOut != null)
                    {
                        obj.AppendFormat(System.Globalization.CultureInfo.InvariantCulture, "v {0} {1} {2}\nv {3} {4} {5}\nv {6} {7} {8}\nf {9} {10} {11}\n", a.X - ox, a.Y - oy, a.Z - oz, b.X - ox, b.Y - oy, b.Z - oz, cc.X - ox, cc.Y - oy, cc.Z - oz, objV + 1, objV + 2, objV + 3);
                        objV += 3;
                    }
                }
                try
                {
                    if (del.Count > 0)
                    {
                        var delSet = new HashSet<BoundPolygon>(del);
                        var keepPolys = new List<BoundPolygon>();
                        var keepMats = new List<byte>();
                        var mats = g.PolygonMaterialIndices;
                        for (int pi = 0; pi < g.Polygons.Length; pi++)
                        {
                            if (delSet.Contains(g.Polygons[pi])) continue;
                            var kp = g.Polygons[pi];
                            kp.Index = keepPolys.Count;
                            keepPolys.Add(kp);
                            if (mats != null && pi < mats.Length) keepMats.Add(mats[pi]);
                        }
                        g.Polygons = keepPolys.ToArray();
                        if (mats != null) g.PolygonMaterialIndices = keepMats.ToArray();
                        g.PolygonsCount = (uint)g.Polygons.Length;
                        if (g.Polygons.Length > 0) { g.UpdateEdgeIndices(); g.UpdateTriangleAreas(); }
                    }
                    removedTotal += del.Count;
                    var bvh = g as BoundBVH;
                    if (g.Polygons == null || g.Polygons.Length == 0) empties.Add(g);
                    else if (bvh != null && del.Count > 0) bvh.BuildBVH();
                }
                catch (Exception ex) { Console.WriteLine("  child fail polys=" + (g.Polygons != null ? g.Polygons.Length : -1) + " del=" + del.Count + " " + ex.Message + "\n" + ex.StackTrace); throw; }
            }
            foreach (var g in empties) comp.DeleteChild(g);
            comp.UpdateChildrenBounds();
            comp.BuildBVH();
            var bytes = y.Save();
            File.WriteAllBytes(Path.Combine(outDir, Path.GetFileName(path)), bytes);
            Console.WriteLine(Path.GetFileName(path) + " removed " + removedTotal + " / " + totalPolys);
        }
        if (objOut != null) File.WriteAllText(objOut, obj.ToString());
    }

    public static void StripBand(string[] ybns, float cx, float cy, float cz, float angDeg, float s0, float s1, float tMax, float zMin, string outDir, string objOut)
    {
        double ang = angDeg * Math.PI / 180.0;
        float ux = (float)Math.Cos(ang), uy = (float)Math.Sin(ang);
        Directory.CreateDirectory(outDir);
        var obj = new System.Text.StringBuilder();
        var ci = System.Globalization.CultureInfo.InvariantCulture;
        int objV = 0;
        foreach (var path in ybns)
        {
            RpfResourceFileEntry e;
            var y = new YbnFile();
            y.Load(ReadRes(path, out e), e);
            var comp = y.Bounds as BoundComposite;
            int removedTotal = 0, totalPolys = 0;
            var empties = new List<Bounds>();
            if (string.IsNullOrEmpty(objOut)) objOut = null;
            bool exportThis = objOut != null;
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                totalPolys += g.Polygons.Length;
                var del = new HashSet<BoundPolygon>();
                for (int pi = 0; pi < g.Polygons.Length; pi++)
                {
                    var poly = g.Polygons[pi];
                    var vs = poly.VertexIndices;
                    if (vs == null || vs.Length == 0) continue;
                    var cen = SharpDX.Vector3.Zero;
                    foreach (var vi in vs) cen += g.GetVertexPos(vi);
                    cen /= vs.Length;
                    float dx = cen.X - cx, dy = cen.Y - cy;
                    float s = dx * ux + dy * uy, t = -dx * uy + dy * ux;
                    if (s < s0 || s > s1 || Math.Abs(t) > tMax || cen.Z < zMin) continue;
                    del.Add(poly);
                    var t3 = poly as BoundPolygonTriangle;
                    if (exportThis && t3 != null)
                    {
                        var a = g.GetVertexPos(t3.vertIndex1); var b = g.GetVertexPos(t3.vertIndex2); var cc = g.GetVertexPos(t3.vertIndex3);
                        int mt = 0;
                        var mats = g.PolygonMaterialIndices;
                        if (mats != null && pi < mats.Length && g.Materials != null && mats[pi] < g.Materials.Length) mt = g.Materials[mats[pi]].Type.Index;
                        obj.AppendFormat(ci, "v {0} {1} {2}\nv {3} {4} {5}\nv {6} {7} {8}\nusemtl m{12}\nf {9} {10} {11}\n", a.X - cx, a.Y - cy, a.Z - cz, b.X - cx, b.Y - cy, b.Z - cz, cc.X - cx, cc.Y - cy, cc.Z - cz, objV + 1, objV + 2, objV + 3, mt);
                        objV += 3;
                    }
                }
                if (del.Count > 0)
                {
                    var keepPolys = new List<BoundPolygon>();
                    var keepMats = new List<byte>();
                    var mats = g.PolygonMaterialIndices;
                    for (int pi = 0; pi < g.Polygons.Length; pi++)
                    {
                        if (del.Contains(g.Polygons[pi])) continue;
                        var kp = g.Polygons[pi];
                        kp.Index = keepPolys.Count;
                        keepPolys.Add(kp);
                        if (mats != null && pi < mats.Length) keepMats.Add(mats[pi]);
                    }
                    g.Polygons = keepPolys.ToArray();
                    if (mats != null) g.PolygonMaterialIndices = keepMats.ToArray();
                    g.PolygonsCount = (uint)g.Polygons.Length;
                    if (g.Polygons.Length > 0) { g.UpdateEdgeIndices(); g.UpdateTriangleAreas(); }
                }
                removedTotal += del.Count;
                var bvh = g as BoundBVH;
                if (g.Polygons == null || g.Polygons.Length == 0) empties.Add(g);
                else if (bvh != null && del.Count > 0) bvh.BuildBVH();
            }
            foreach (var g in empties) comp.DeleteChild(g);
            comp.UpdateChildrenBounds();
            comp.BuildBVH();
            File.WriteAllBytes(Path.Combine(outDir, Path.GetFileName(path)), y.Save());
            Console.WriteLine(Path.GetFileName(path) + " removed " + removedTotal + " / " + totalPolys);
        }
        if (objOut != null) { File.WriteAllText(objOut, obj.ToString()); Console.WriteLine("obj tris " + objV / 3); }
    }

    static List<SharpDX.Vector3> ClipS(List<SharpDX.Vector3> poly, Func<SharpDX.Vector3, float> sOf, float plane, bool keepBelow)
    {
        var res = new List<SharpDX.Vector3>();
        int n = poly.Count;
        for (int i = 0; i < n; i++)
        {
            var a = poly[i]; var b = poly[(i + 1) % n];
            float sa = sOf(a) - plane, sb = sOf(b) - plane;
            bool ina = keepBelow ? sa <= 0 : sa >= 0;
            bool inb = keepBelow ? sb <= 0 : sb >= 0;
            if (ina) res.Add(a);
            if (ina != inb)
            {
                float k = sa / (sa - sb);
                res.Add(a + (b - a) * k);
            }
        }
        return res;
    }

    public static void StripClip(string[] ybns, float cx, float cy, float cz, float angDeg, float s0, float s1, float tMax, float zMin, string outDir, string objOut)
    {
        double ang = angDeg * Math.PI / 180.0;
        float ux = (float)Math.Cos(ang), uy = (float)Math.Sin(ang);
        Func<SharpDX.Vector3, float> sOf = v => (v.X - cx) * ux + (v.Y - cy) * uy;
        Func<SharpDX.Vector3, float> tOf = v => -(v.X - cx) * uy + (v.Y - cy) * ux;
        Directory.CreateDirectory(outDir);
        var obj = new System.Text.StringBuilder();
        var ci = System.Globalization.CultureInfo.InvariantCulture;
        int objV = 0;
        Action<SharpDX.Vector3, SharpDX.Vector3, SharpDX.Vector3, int> emit = (a, b, c, mt) =>
        {
            obj.AppendFormat(ci, "v {0} {1} {2}\nv {3} {4} {5}\nv {6} {7} {8}\nusemtl m{12}\nf {9} {10} {11}\n", a.X - cx, a.Y - cy, a.Z - cz, b.X - cx, b.Y - cy, b.Z - cz, c.X - cx, c.Y - cy, c.Z - cz, objV + 1, objV + 2, objV + 3, mt);
            objV += 3;
        };
        foreach (var path in ybns)
        {
            RpfResourceFileEntry e;
            var y = new YbnFile();
            y.Load(ReadRes(path, out e), e);
            var comp = y.Bounds as BoundComposite;
            int removed = 0, clipped = 0, added = 0, total = 0;
            var empties = new List<Bounds>();
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                total += g.Polygons.Length;
                var del = new HashSet<BoundPolygon>();
                var adds = new List<Tuple<SharpDX.Vector3, SharpDX.Vector3, SharpDX.Vector3, byte>>();
                var mats = g.PolygonMaterialIndices;
                for (int pi = 0; pi < g.Polygons.Length; pi++)
                {
                    var t3 = g.Polygons[pi] as BoundPolygonTriangle;
                    if (t3 == null)
                    {
                        var op = g.Polygons[pi];
                        var ovs = op.VertexIndices;
                        if (ovs == null || ovs.Length == 0) continue;
                        var oc = SharpDX.Vector3.Zero;
                        foreach (var vi in ovs) oc += g.GetVertexPos(vi);
                        oc /= ovs.Length;
                        float os = sOf(oc);
                        if (os >= s0 - 0.5f && os <= s1 + 0.5f && Math.Abs(tOf(oc)) <= tMax && oc.Z >= zMin)
                        {
                            del.Add(op);
                            removed++;
                            float pad = (op is BoundPolygonBox) ? 0.0f : 0.25f;
                            float smin = float.MaxValue, smax = float.MinValue, tmin = float.MaxValue, tmax2 = float.MinValue, zmn = float.MaxValue, zmx = float.MinValue;
                            foreach (var vi in ovs)
                            {
                                var vp = g.GetVertexPos(vi);
                                smin = Math.Min(smin, sOf(vp)); smax = Math.Max(smax, sOf(vp));
                                tmin = Math.Min(tmin, tOf(vp)); tmax2 = Math.Max(tmax2, tOf(vp));
                                zmn = Math.Min(zmn, vp.Z); zmx = Math.Max(zmx, vp.Z);
                            }
                            smin = Math.Max(smin - pad, s0); smax = Math.Min(smax + pad, s1);
                            tmin -= pad; tmax2 += pad; zmn -= pad; zmx += pad;
                            if (smax > smin)
                            {
                                byte omb = (mats != null && pi < mats.Length) ? mats[pi] : (byte)0;
                                int omt = (g.Materials != null && omb < g.Materials.Length) ? (int)g.Materials[omb].Type.Index : 0;
                                Func<float, float, float, SharpDX.Vector3> W = (ss, tt, zz) => new SharpDX.Vector3(cx + ss * ux - tt * uy, cy + ss * uy + tt * ux, zz);
                                var P = new SharpDX.Vector3[8];
                                for (int k = 0; k < 8; k++) P[k] = W((k & 1) == 0 ? smin : smax, (k & 2) == 0 ? tmin : tmax2, (k & 4) == 0 ? zmn : zmx);
                                int[] q = { 0, 2, 3, 1, 4, 5, 7, 6, 0, 1, 5, 4, 2, 6, 7, 3, 0, 4, 6, 2, 1, 3, 7, 5 };
                                for (int k = 0; k < 24; k += 4)
                                {
                                    emit(P[q[k]], P[q[k + 1]], P[q[k + 2]], omt);
                                    emit(P[q[k]], P[q[k + 2]], P[q[k + 3]], omt);
                                }
                            }
                        }
                        continue;
                    }
                    var A = g.GetVertexPos(t3.vertIndex1); var B = g.GetVertexPos(t3.vertIndex2); var C = g.GetVertexPos(t3.vertIndex3);
                    var cen = (A + B + C) / 3f;
                    if (Math.Abs(tOf(cen)) > tMax || cen.Z < zMin) continue;
                    float sa = sOf(A), sb = sOf(B), sc = sOf(C);
                    float mn = Math.Min(sa, Math.Min(sb, sc)), mx = Math.Max(sa, Math.Max(sb, sc));
                    if (mx <= s0 || mn >= s1) continue;
                    byte mb = (mats != null && pi < mats.Length) ? mats[pi] : (byte)0;
                    int mt = (g.Materials != null && mb < g.Materials.Length) ? (int)g.Materials[mb].Type.Index : 0;
                    del.Add(t3);
                    var tri = new List<SharpDX.Vector3> { A, B, C };
                    var inner = ClipS(ClipS(tri, sOf, s0, false), sOf, s1, true);
                    for (int k = 1; k + 1 < inner.Count; k++) emit(inner[0], inner[k], inner[k + 1], mt);
                    if (mn >= s0 && mx <= s1) { removed++; continue; }
                    clipped++;
                    foreach (var part in new[] { ClipS(tri, sOf, s0, true), ClipS(tri, sOf, s1, false) })
                    {
                        if (part.Count < 3) continue;
                        for (int k = 1; k + 1 < part.Count; k++) adds.Add(Tuple.Create(part[0], part[k], part[k + 1], mb));
                    }
                }
                if (del.Count == 0) continue;
                var keepPolys = new List<BoundPolygon>();
                var keepMats = new List<byte>();
                for (int pi = 0; pi < g.Polygons.Length; pi++)
                {
                    if (del.Contains(g.Polygons[pi])) continue;
                    var kp = g.Polygons[pi];
                    kp.Index = keepPolys.Count;
                    keepPolys.Add(kp);
                    if (mats != null && pi < mats.Length) keepMats.Add(mats[pi]);
                }
                g.Polygons = keepPolys.ToArray();
                if (mats != null) g.PolygonMaterialIndices = keepMats.ToArray();
                g.PolygonsCount = (uint)g.Polygons.Length;
                foreach (var ad in adds)
                {
                    var ia = g.AddVertex(); g.SetVertexPos(ia, ad.Item1);
                    var ib = g.AddVertex(); g.SetVertexPos(ib, ad.Item2);
                    var ic = g.AddVertex(); g.SetVertexPos(ic, ad.Item3);
                    var np = g.AddPolygon(BoundPolygonType.Triangle) as BoundPolygonTriangle;
                    np.vertIndex1 = ia; np.vertIndex2 = ib; np.vertIndex3 = ic;
                    var pm = g.PolygonMaterialIndices;
                    if (pm != null && np.Index < pm.Length) pm[np.Index] = ad.Item4;
                    added++;
                }
                if (g.Polygons.Length == 0) { empties.Add(g); continue; }
                g.UpdateEdgeIndices();
                g.UpdateTriangleAreas();
                g.CalculateVertsShrunkByMargin();
                var bvh = g as BoundBVH;
                if (bvh != null) bvh.BuildBVH();
            }
            foreach (var g in empties) comp.DeleteChild(g);
            comp.UpdateChildrenBounds();
            comp.BuildBVH();
            File.WriteAllBytes(Path.Combine(outDir, Path.GetFileName(path)), y.Save());
            Console.WriteLine(Path.GetFileName(path) + " removed " + removed + " clipped " + clipped + " added " + added + " / " + total);
        }
        if (!string.IsNullOrEmpty(objOut)) { File.WriteAllText(objOut, obj.ToString()); Console.WriteLine("obj tris " + objV / 3); }
    }

    public static void StripBox(string[] ybns, float cx, float cy, float cz, float nx, float ny, float s0, float s1, float d0, float d1, float z0, float z1, string outDir, string objOut)
    {
        var obj = new System.Text.StringBuilder();
        var ci = System.Globalization.CultureInfo.InvariantCulture;
        int objV = 0;
        Action<SharpDX.Vector3, SharpDX.Vector3, SharpDX.Vector3, int> emit = (a, b, c, mt) =>
        {
            obj.AppendFormat(ci, "v {0} {1} {2}\nv {3} {4} {5}\nv {6} {7} {8}\nusemtl m{12}\nf {9} {10} {11}\n", a.X - cx, a.Y - cy, a.Z - cz, b.X - cx, b.Y - cy, b.Z - cz, c.X - cx, c.Y - cy, c.Z - cz, objV + 1, objV + 2, objV + 3, mt);
            objV += 3;
        };
        float nl = (float)Math.Sqrt(nx * nx + ny * ny);
        nx /= nl; ny /= nl;
        float ux = -ny, uy = nx;
        Func<SharpDX.Vector3, float> sOf = v => (v.X - cx) * ux + (v.Y - cy) * uy;
        Func<SharpDX.Vector3, float> dOf = v => (v.X - cx) * nx + (v.Y - cy) * ny;
        Func<SharpDX.Vector3, float> zOf = v => v.Z - cz;
        Directory.CreateDirectory(outDir);
        foreach (var path in ybns)
        {
            RpfResourceFileEntry e;
            var y = new YbnFile();
            y.Load(ReadRes(path, out e), e);
            var comp = y.Bounds as BoundComposite;
            int removed = 0, clipped = 0, added = 0;
            var empties = new List<Bounds>();
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                var del = new HashSet<BoundPolygon>();
                var adds = new List<Tuple<SharpDX.Vector3, SharpDX.Vector3, SharpDX.Vector3, byte>>();
                var mats = g.PolygonMaterialIndices;
                for (int pi = 0; pi < g.Polygons.Length; pi++)
                {
                    var t3 = g.Polygons[pi] as BoundPolygonTriangle;
                    if (t3 == null)
                    {
                        var op = g.Polygons[pi];
                        var ovs = op.VertexIndices;
                        if (ovs == null || ovs.Length == 0) continue;
                        var oc = SharpDX.Vector3.Zero;
                        foreach (var vi in ovs) oc += g.GetVertexPos(vi);
                        oc /= ovs.Length;
                        float os = sOf(oc), od = dOf(oc), oz = zOf(oc);
                        if (os >= s0 && os <= s1 && od >= d0 && od <= d1 && oz >= z0 && oz <= z1) { del.Add(op); removed++; }
                        continue;
                    }
                    var A = g.GetVertexPos(t3.vertIndex1); var B = g.GetVertexPos(t3.vertIndex2); var C = g.GetVertexPos(t3.vertIndex3);
                    var cen = (A + B + C) / 3f;
                    float cd = dOf(cen);
                    if (cd < d0 || cd > d1) continue;
                    var tri = new List<SharpDX.Vector3> { A, B, C };
                    float smn = Math.Min(sOf(A), Math.Min(sOf(B), sOf(C))), smx = Math.Max(sOf(A), Math.Max(sOf(B), sOf(C)));
                    float zmn = Math.Min(zOf(A), Math.Min(zOf(B), zOf(C))), zmx = Math.Max(zOf(A), Math.Max(zOf(B), zOf(C)));
                    if (smx <= s0 || smn >= s1 || zmx <= z0 || zmn >= z1) continue;
                    byte mb = (mats != null && pi < mats.Length) ? mats[pi] : (byte)0;
                    del.Add(t3);
                    var outside = new List<List<SharpDX.Vector3>>();
                    var rest = tri;
                    outside.Add(ClipS(rest, sOf, s0, true)); rest = ClipS(rest, sOf, s0, false);
                    outside.Add(ClipS(rest, sOf, s1, false)); rest = ClipS(rest, sOf, s1, true);
                    outside.Add(ClipS(rest, zOf, z0, true)); rest = ClipS(rest, zOf, z0, false);
                    int mtx = (g.Materials != null && mb < g.Materials.Length) ? (int)g.Materials[mb].Type.Index : 0;
                    outside.Add(ClipS(rest, zOf, z1, false));
                    var inner = ClipS(rest, zOf, z1, true);
                    for (int k = 1; k + 1 < inner.Count; k++) emit(inner[0], inner[k], inner[k + 1], mtx);
                    bool any = false;
                    foreach (var part in outside)
                    {
                        if (part.Count < 3) continue;
                        any = true;
                        for (int k = 1; k + 1 < part.Count; k++) adds.Add(Tuple.Create(part[0], part[k], part[k + 1], mb));
                    }
                    if (any) clipped++; else removed++;
                }
                if (del.Count == 0) continue;
                var keepPolys = new List<BoundPolygon>();
                var keepMats = new List<byte>();
                for (int pi = 0; pi < g.Polygons.Length; pi++)
                {
                    if (del.Contains(g.Polygons[pi])) continue;
                    var kp = g.Polygons[pi];
                    kp.Index = keepPolys.Count;
                    keepPolys.Add(kp);
                    if (mats != null && pi < mats.Length) keepMats.Add(mats[pi]);
                }
                g.Polygons = keepPolys.ToArray();
                if (mats != null) g.PolygonMaterialIndices = keepMats.ToArray();
                g.PolygonsCount = (uint)g.Polygons.Length;
                foreach (var ad in adds)
                {
                    var ia = g.AddVertex(); g.SetVertexPos(ia, ad.Item1);
                    var ib = g.AddVertex(); g.SetVertexPos(ib, ad.Item2);
                    var ic = g.AddVertex(); g.SetVertexPos(ic, ad.Item3);
                    var np = g.AddPolygon(BoundPolygonType.Triangle) as BoundPolygonTriangle;
                    np.vertIndex1 = ia; np.vertIndex2 = ib; np.vertIndex3 = ic;
                    var pm = g.PolygonMaterialIndices;
                    if (pm != null && np.Index < pm.Length) pm[np.Index] = ad.Item4;
                    added++;
                }
                if (g.Polygons.Length == 0) { empties.Add(g); continue; }
                g.UpdateEdgeIndices();
                g.UpdateTriangleAreas();
                g.CalculateVertsShrunkByMargin();
                var bvh = g as BoundBVH;
                if (bvh != null) bvh.BuildBVH();
            }
            foreach (var g in empties) comp.DeleteChild(g);
            comp.UpdateChildrenBounds();
            comp.BuildBVH();
            File.WriteAllBytes(Path.Combine(outDir, Path.GetFileName(path)), y.Save());
            Console.WriteLine(Path.GetFileName(path) + " removed " + removed + " clipped " + clipped + " added " + added);
        }
        if (!string.IsNullOrEmpty(objOut)) { File.WriteAllText(objOut, obj.ToString()); Console.WriteLine("obj tris " + objV / 3); }
    }

    public static void CheckBand(string[] ybns, float cx, float cy, float angDeg, float s0, float s1, float tMax, float zMin)
    {
        double ang = angDeg * Math.PI / 180.0;
        float ux = (float)Math.Cos(ang), uy = (float)Math.Sin(ang);
        foreach (var path in ybns)
        {
            RpfResourceFileEntry e;
            var y = new YbnFile();
            y.Load(ReadRes(path, out e), e);
            var comp = y.Bounds as BoundComposite;
            int hits = 0, prims = 0;
            var kinds = new Dictionary<string, int>();
            foreach (var c in comp.Children.data_items)
            {
                if (!(c is BoundGeometry))
                {
                    var cb = c.BoxCenter;
                    var k = c.GetType().Name;
                    float cs = (cb.X - cx) * ux + (cb.Y - cy) * uy;
                    if (cs >= s0 && cs <= s1) { kinds[k] = (kinds.ContainsKey(k) ? kinds[k] : 0) + 1; }
                    continue;
                }
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                foreach (var p in g.Polygons)
                {
                    var t3 = p as BoundPolygonTriangle;
                    if (t3 == null)
                    {
                        var ovs = p.VertexIndices;
                        if (ovs == null || ovs.Length == 0) continue;
                        var oc = SharpDX.Vector3.Zero;
                        foreach (var vi in ovs) oc += g.GetVertexPos(vi);
                        oc /= ovs.Length;
                        float os = (oc.X - cx) * ux + (oc.Y - cy) * uy;
                        float ot = -(oc.X - cx) * uy + (oc.Y - cy) * ux;
                        if (os >= s0 - 0.5f && os <= s1 + 0.5f && Math.Abs(ot) <= tMax && oc.Z >= zMin) prims++;
                        continue;
                    }
                    var vs = new[] { g.GetVertexPos(t3.vertIndex1), g.GetVertexPos(t3.vertIndex2), g.GetVertexPos(t3.vertIndex3) };
                    var cen = (vs[0] + vs[1] + vs[2]) / 3f;
                    float t = -(cen.X - cx) * uy + (cen.Y - cy) * ux;
                    if (Math.Abs(t) > tMax || cen.Z < zMin) continue;
                    float mn = float.MaxValue, mx = float.MinValue;
                    foreach (var v in vs) { float s = (v.X - cx) * ux + (v.Y - cy) * uy; mn = Math.Min(mn, s); mx = Math.Max(mx, s); }
                    if (mx > s0 + 0.05f && mn < s1 - 0.05f) hits++;
                }
            }
            Console.WriteLine("CHECK " + Path.GetFileName(path) + " overlapping=" + hits + " primitives=" + prims + " childPrims=" + string.Join(",", kinds.Select(kv => kv.Key + ":" + kv.Value)));
        }
    }

    public static void BuildYtdMulti(string outFile, string[] ydrFiles, string[] ytds)
    {
        var map = new Dictionary<string, Texture>();
        RpfResourceFileEntry e;
        foreach (var yf in ydrFiles)
        {
            var ydr = new YdrFile();
            ydr.Load(ReadRes(yf, out e), e);
            var emb = ydr.Drawable.ShaderGroup.TextureDictionary;
            if (emb != null && emb.Textures != null)
                foreach (var t in emb.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
        }
        foreach (var path in ytds)
        {
            var y = new YtdFile();
            y.Load(ReadRes(path, out e), e);
            foreach (var t in y.TextureDict.Textures.data_items) map[t.Name.ToLowerInvariant()] = t;
        }
        var list = map.Values.OrderBy(t => t.Name.ToLowerInvariant()).ToList();
        var td = new TextureDictionary();
        td.BuildFromTextureList(list);
        var outY = new YtdFile();
        outY.TextureDict = td;
        var bytes = outY.Save();
        File.WriteAllBytes(outFile, bytes);
        Console.WriteLine("YTD " + list.Count + " textures " + bytes.Length + " bytes");
    }

    public static void ExportObj(string[] files, float ox, float oy, float oz, float x0, float y0, float z0, float x1, float y1, float z1, string objOut)
    {
        var obj = new System.Text.StringBuilder();
        int objV = 0;
        var ci = System.Globalization.CultureInfo.InvariantCulture;
        foreach (var path in files)
        {
            var y = new YbnFile();
            y.Load(File.ReadAllBytes(path));
            var comp = y.Bounds as BoundComposite;
            if (comp == null) continue;
            foreach (var c in comp.Children.data_items)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                foreach (var poly in g.Polygons)
                {
                    var t = poly as BoundPolygonTriangle;
                    if (t == null) continue;
                    var a = g.GetVertexPos(t.vertIndex1); var b = g.GetVertexPos(t.vertIndex2); var cc = g.GetVertexPos(t.vertIndex3);
                    var cen = (a + b + cc) / 3f - new SharpDX.Vector3(ox, oy, oz);
                    if (cen.X < x0 || cen.X > x1 || cen.Y < y0 || cen.Y > y1 || cen.Z < z0 || cen.Z > z1) continue;
                    obj.AppendFormat(ci, "v {0} {1} {2}\nv {3} {4} {5}\nv {6} {7} {8}\nf {9} {10} {11}\n", a.X - ox, a.Y - oy, a.Z - oz, b.X - ox, b.Y - oy, b.Z - oz, cc.X - ox, cc.Y - oy, cc.Z - oz, objV + 1, objV + 2, objV + 3);
                    objV += 3;
                }
            }
        }
        File.WriteAllText(objOut, obj.ToString());
        Console.WriteLine("tris " + objV / 3);
    }

    public static void HeightGrid(float x0, float y0, float x1, float y1, float z0, float z1, float cs, string outFile)
    {
        int nx = (int)Math.Ceiling((x1 - x0) / cs), ny = (int)Math.Ceiling((y1 - y0) / cs);
        var top = new float[nx * ny];
        var low = new float[nx * ny];
        for (int i = 0; i < top.Length; i++) { top[i] = -1e9f; low[i] = 1e9f; }
        var byName = new Dictionary<string, RpfFileEntry>();
        foreach (var fe in Entries(".ybn", "levels"))
        {
            var n = fe.NameLower;
            if (n.StartsWith("ma@")) continue;
            RpfFileEntry prev;
            if (byName.TryGetValue(n, out prev) && prev.Path.ToLowerInvariant().Contains("update") && !fe.Path.ToLowerInvariant().Contains("update")) continue;
            byName[n] = fe;
        }
        var names = new HashSet<string>(byName.Keys);
        int files = 0, tris = 0;
        foreach (var kv in byName)
        {
            var n = kv.Key;
            var bare = n.StartsWith("hi@") ? n.Substring(3) : n;
            if (n.StartsWith("hi@") ? names.Contains("hi@hei_" + bare) : names.Contains("hei_" + bare)) continue;
            var fe = kv.Value;
            YbnFile y;
            try { y = new YbnFile(); y.Load(fe.File.ExtractFile(fe), fe); } catch { continue; }
            var b = y.Bounds;
            if (b == null) continue;
            if (b.BoxMax.X < x0 || b.BoxMin.X > x1 || b.BoxMax.Y < y0 || b.BoxMin.Y > y1 || b.BoxMax.Z < z0 || b.BoxMin.Z > z1) continue;
            var comp = b as BoundComposite;
            var kids = new List<Bounds>();
            if (comp != null && comp.Children != null && comp.Children.data_items != null) kids.AddRange(comp.Children.data_items.Where(c => c != null));
            else kids.Add(b);
            files++;
            foreach (var c in kids)
            {
                var g = c as BoundGeometry;
                if (g == null || g.Polygons == null) continue;
                foreach (var poly in g.Polygons)
                {
                    var t = poly as BoundPolygonTriangle;
                    if (t == null) continue;
                    var A = g.GetVertexPos(t.vertIndex1); var B = g.GetVertexPos(t.vertIndex2); var Cc = g.GetVertexPos(t.vertIndex3);
                    float ux = B.X - A.X, uy = B.Y - A.Y, uz = B.Z - A.Z, vx = Cc.X - A.X, vy = Cc.Y - A.Y, vz = Cc.Z - A.Z;
                    float nzz = ux * vy - uy * vx;
                    float nl = (float)Math.Sqrt((uy * vz - uz * vy) * (uy * vz - uz * vy) + (uz * vx - ux * vz) * (uz * vx - ux * vz) + nzz * nzz);
                    if (Math.Abs(nzz) < 1e-6f || nl < 1e-6f) continue;
                    bool up = nzz / nl > 0.35f;
                    float mnx = Math.Min(A.X, Math.Min(B.X, Cc.X)), mxx = Math.Max(A.X, Math.Max(B.X, Cc.X));
                    float mny = Math.Min(A.Y, Math.Min(B.Y, Cc.Y)), mxy = Math.Max(A.Y, Math.Max(B.Y, Cc.Y));
                    if (mxx < x0 || mnx > x1 || mxy < y0 || mny > y1) continue;
                    tris++;
                    int gx0 = Math.Max(0, (int)Math.Floor((mnx - x0) / cs)), gx1 = Math.Min(nx - 1, (int)Math.Floor((mxx - x0) / cs));
                    int gy0 = Math.Max(0, (int)Math.Floor((mny - y0) / cs)), gy1 = Math.Min(ny - 1, (int)Math.Floor((mxy - y0) / cs));
                    float d = (B.Y - Cc.Y) * (A.X - Cc.X) + (Cc.X - B.X) * (A.Y - Cc.Y);
                    for (int gx = gx0; gx <= gx1; gx++)
                        for (int gy = gy0; gy <= gy1; gy++)
                        {
                            float px = x0 + (gx + 0.5f) * cs, py = y0 + (gy + 0.5f) * cs;
                            float l1 = ((B.Y - Cc.Y) * (px - Cc.X) + (Cc.X - B.X) * (py - Cc.Y)) / d;
                            float l2 = ((Cc.Y - A.Y) * (px - Cc.X) + (A.X - Cc.X) * (py - Cc.Y)) / d;
                            float l3 = 1 - l1 - l2;
                            if (l1 < -0.02f || l2 < -0.02f || l3 < -0.02f) continue;
                            float z = l1 * A.Z + l2 * B.Z + l3 * Cc.Z;
                            if (z < z0 || z > z1) continue;
                            int i = gy * nx + gx;
                            if (z > top[i]) top[i] = z;
                            if (up && z < low[i]) low[i] = z;
                        }
                }
            }
        }
        using (var w = new BinaryWriter(File.Create(outFile)))
        {
            w.Write(nx); w.Write(ny); w.Write(x0); w.Write(y0); w.Write(cs);
            foreach (var v in top) w.Write(v);
            foreach (var v in low) w.Write(v);
        }
        Console.WriteLine("grid " + nx + "x" + ny + " files " + files + " tris " + tris);
    }

    public static void DumpBounds(string path)
    {
        var fe = RM.GetEntry(path) as RpfFileEntry;
        var y = new YbnFile();
        y.Load(fe.File.ExtractFile(fe), fe);
        var b = y.Bounds;
        Console.WriteLine(path + " type=" + b.Type + " min=" + b.BoxMin + " max=" + b.BoxMax);
        var comp = b as BoundComposite;
        if (comp != null && comp.Children != null && comp.Children.data_items != null)
        {
            int i = 0;
            foreach (var c in comp.Children.data_items)
            {
                if (c == null) { i++; continue; }
                var g = c as BoundGeometry;
                Console.WriteLine(string.Format("  child {0} type={1} min={2} max={3} polys={4}", i, c.Type, c.BoxMin + c.Position, c.BoxMax + c.Position, g != null ? g.Polygons.Length : 0));
                i++;
            }
        }
    }
}
