param(
	[string]$DllPath,
	[string]$LogPath
)

$ErrorActionPreference = "Stop"

# Resolve to absolute paths BEFORE changing directory.
$DllPath = [System.IO.Path]::GetFullPath($DllPath)
$LogPath = [System.IO.Path]::GetFullPath($LogPath)

function Write-Log($line) {
	Add-Content -LiteralPath $LogPath -Value $line
}

# The installer runs this script from its NSIS temp folder, which contains NSIS's
# 32-bit System.dll plugin. Add-Type's compiler resolves "System.dll" from the
# process working directory first, so it picked that file up and failed with
# "incorrect format". Move both the PowerShell location and the process working
# directory somewhere safe. (Set-Location alone does not change the process
# directory.)
$safeDir = [Environment]::GetFolderPath("Windows")
Set-Location -LiteralPath $safeDir
[System.IO.Directory]::SetCurrentDirectory($safeDir)

try {
	Add-Type -Namespace EqApoInstaller -Name NativeMethods -MemberDefinition @"
	[System.Runtime.InteropServices.DllImport("kernel32.dll", SetLastError = true, CharSet = System.Runtime.InteropServices.CharSet.Unicode)]
	public static extern System.IntPtr LoadLibrary(string lpFileName);

	[System.Runtime.InteropServices.DllImport("kernel32.dll")]
	public static extern bool FreeLibrary(System.IntPtr hModule);
"@
} catch {
	Write-Log ""
	Write-Log "64-bit LoadLibrary diagnostic"
	Write-Log "Add-Type failed: $($_.Exception.Message)"
	exit 2
}

Write-Log ""
Write-Log "64-bit LoadLibrary diagnostic"
Write-Log "Path: $DllPath"

$handle = [EqApoInstaller.NativeMethods]::LoadLibrary($DllPath)
if ($handle -eq [IntPtr]::Zero) {
	$errorCode = [Runtime.InteropServices.Marshal]::GetLastWin32Error()
	$message = (New-Object ComponentModel.Win32Exception($errorCode)).Message
	Write-Log "LoadLibrary failed. GetLastError=$errorCode. Message: $message"
	exit 1
}

[void][EqApoInstaller.NativeMethods]::FreeLibrary($handle)
Write-Log "LoadLibrary OK."
exit 0
