using System.IO;

namespace PlayerCareer.Core
{
    public readonly struct LocalAssetReference
    {
        public string? FilePath { get; }
        public string? InlineSvg { get; }
        public bool IsFallback => InlineSvg != null;

        public LocalAssetReference(string filePath)
        {
            FilePath = filePath;
            InlineSvg = null;
        }

        public LocalAssetReference(string filePath, string inlineSvg)
        {
            FilePath = filePath;
            InlineSvg = inlineSvg;
        }
    }

    /// <summary>Resolve only local assets. Call during loading, not in a frame loop.</summary>
    public static class LocalAssetResolver
    {
        public static LocalAssetReference ResolveCrest(string assetRoot, string clubId, string primaryHex, string secondaryHex)
        {
            string path = Path.Combine(assetRoot, "crests", clubId + ".png");
            if (File.Exists(path)) return new LocalAssetReference(path);
            string p = SafeColor(primaryHex);
            string s = SafeColor(secondaryHex);
            string svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 128 144\"><path fill=\"" + p + "\" stroke=\"" + s + "\" stroke-width=\"8\" d=\"M8 8h112v70c0 28-24 44-56 58C32 122 8 106 8 78z\"/><path fill=\"" + s + "\" d=\"M24 24h80v53c0 17-16 28-40 40-24-12-40-23-40-40z\" opacity=\".22\"/></svg>";
            return new LocalAssetReference(path, svg);
        }

        public static LocalAssetReference ResolveFace(string assetRoot, string playerId)
        {
            string path = Path.Combine(assetRoot, "faces", playerId + ".png");
            if (File.Exists(path)) return new LocalAssetReference(path);
            const string svg = "<svg xmlns=\"http://www.w3.org/2000/svg\" viewBox=\"0 0 96 96\"><circle cx=\"48\" cy=\"48\" r=\"46\" fill=\"#263746\"/><circle cx=\"48\" cy=\"35\" r=\"17\" fill=\"#91a4ae\"/><path fill=\"#91a4ae\" d=\"M16 88c3-21 15-32 32-32s29 11 32 32z\"/></svg>";
            return new LocalAssetReference(path, svg);
        }

        private static string SafeColor(string hex)
        {
            if (hex == null || hex.Length != 7 || hex[0] != '#') return "#666666";
            for (int i = 1; i < hex.Length; i++)
            {
                char c = hex[i];
                if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f') || (c >= 'A' && c <= 'F'))) return "#666666";
            }
            return hex;
        }
    }
}
