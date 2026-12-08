param([string]$Script)
$ErrorActionPreference = "Stop"
$cw = "C:\Users\tamim\Desktop\Desktop\[Tools]\[CodeWalker]\CodeWalker30_dev46"
$gta = "C:\Program Files\Rockstar Games\Grand Theft Auto V Legacy"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path
[System.IO.Directory]::SetCurrentDirectory($cw)
$refs = @((Join-Path $cw "SharpDX.dll"), (Join-Path $cw "SharpDX.Mathematics.dll"), (Join-Path $cw "CodeWalker.Core.dll"), "System.Core.dll", "System.Xml.dll", "System.Xml.Linq.dll", "C:\Windows\Microsoft.NET\Framework64\v4.0.30319\netstandard.dll")
foreach ($r in $refs[0..2]) { Add-Type -LiteralPath $r }
Add-Type -Path (Join-Path $here "cwtool.cs") -ReferencedAssemblies $refs
[CwTool]::Init($gta)
Invoke-Expression $Script

