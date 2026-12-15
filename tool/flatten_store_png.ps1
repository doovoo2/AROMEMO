# 스토어에 올릴 홍보 이미지에서 투명 채널을 없앱니다(24비트 PNG). 홍보 이미지를 다시 만든 뒤 실행합니다.
#   tool\flatten_store_png.ps1
# 불투명하지 않은 픽셀이 있거나 변환 뒤 색이 달라지면 그 파일을 바꾸지 않고 멈춥니다.
param([string]$Dir = (Join-Path $PSScriptRoot '..\docs\store_assets\promo'))
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.IO; using System.Runtime.InteropServices;
public static class StorePng {
  static byte[] Pixels(Bitmap b) {
    var d = b.LockBits(new Rectangle(0, 0, b.Width, b.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
    try { var p = new byte[d.Stride * b.Height]; Marshal.Copy(d.Scan0, p, 0, p.Length); return p; }
    finally { b.UnlockBits(d); }
  }
  public static bool Flatten(string path) {
    var src = File.ReadAllBytes(path);
    if (src[25] == 2) return false; // 이미 24비트
    byte[] before, output;
    using (var ms = new MemoryStream(src)) using (var b = new Bitmap(ms)) {
      before = Pixels(b);
      for (int i = 3; i < before.Length; i += 4) if (before[i] != 255) throw new Exception("투명한 픽셀이 있습니다: " + path);
      using (var rgb = b.Clone(new Rectangle(0, 0, b.Width, b.Height), PixelFormat.Format24bppRgb))
      using (var o = new MemoryStream()) { rgb.Save(o, ImageFormat.Png); output = o.ToArray(); }
    }
    if (output[25] != 2) throw new Exception("24비트로 저장되지 않았습니다: " + path);
    using (var ms = new MemoryStream(output)) using (var b = new Bitmap(ms)) {
      var after = Pixels(b);
      if (after.Length != before.Length) throw new Exception("크기가 달라졌습니다: " + path);
      for (int i = 0; i < after.Length; i++) if (after[i] != before[i]) throw new Exception("색이 달라졌습니다: " + path);
    }
    File.WriteAllBytes(path, output);
    return true;
  }
}
'@
$files = @(Get-ChildItem -Path $Dir -Directory | ForEach-Object { Get-ChildItem $_.FullName -File -Filter *.png } |
    Where-Object { $_.Name -match '^(play|appstore)_' })
$changed = 0
foreach ($file in $files) { if ([StorePng]::Flatten($file.FullName)) { $changed++ } }
"스토어 이미지 $($files.Count)장 확인, ${changed}장에서 투명 채널 제거"
