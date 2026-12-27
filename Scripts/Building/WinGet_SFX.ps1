# Build Sophia.Script.for.Windows.11.v*_WinGet.exe for WinGet
# The EXE is a 7-Zip SFX archive of the src\Sophia_Script_for_Windows_11 folder: the 7-Zip SFX module for installers, the config, and the 7z archive in one file
# It extracts the archive to the desktop, opens the extracted folder, and deletes itself: Scripts\Building\Launcher\WinGet_SFX_config.txt
# 7-Zip and Windows SDK are preinstalled on GitHub runners

Write-Verbose -Message "Building WinGet SFX archive" -Verbose

# https://github.com/farag2/Sophia-Script-for-Windows/blob/main/Sophia_Script_Releases.json
$Latest_Release_Windows_11 = (Get-Content -Path "Sophia_Script_Releases.json" -Raw | ConvertFrom-Json).Sophia_Script_Windows_11

$SFX = "Sophia_Script\Sophia.Script.for.Windows.11.v$($Latest_Release_Windows_11)_WinGet.exe"

New-Item -Path "Sophia_Script" -ItemType Directory -Force

# Download LZMA SDK: it contains 7zSD.sfx, the 7-Zip SFX module for installers
# https://www.7-zip.org/sdk.html
$Parameters = @{
	Uri             = "https://api.github.com/repos/ip7z/7zip/releases/latest"
	UseBasicParsing = $true
	Verbose         = $true
}
$URL = ((Invoke-RestMethod @Parameters).assets | Where-Object -FilterScript {$_.name -match "lzma"}).browser_download_url

$Parameters = @{
	Uri             = $URL
	OutFile         = "$env:TEMP\lzma.7z"
	UseBasicParsing = $true
	Verbose         = $true
}
Invoke-WebRequest @Parameters

# Extract 7zSD.sfx only
& "$env:ProgramFiles\7-Zip\7z.exe" e "$env:TEMP\lzma.7z" 7zSD.sfx -r "-o$env:TEMP" -y

# 7zSD.sfx has no manifest, and its file description contains the "Setup" word, so Windows takes it for an installer and asks for administrator rights
# Add the manifest so that it runs with the rights of the user
$mt = (Get-ChildItem -Path "${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\mt.exe" | Select-Object -Last 1).FullName
& $mt -nologo -manifest "Scripts\Building\Launcher\WinGet_SFX.manifest" "-outputresource:$env:TEMP\7zSD.sfx;#1"

if (-not (Select-String -Path "$env:TEMP\7zSD.sfx" -Pattern "requestedExecutionLevel" -Quiet))
{
	Write-Warning -Message "The manifest wasn't added to 7zSD.sfx."

	# Exit with a non-zero status to fail the job
	exit 1
}

# Files are stored without the "src\Sophia_Script_for_Windows_11" path: the folder with the script version in its name is created by the config while extracting
& "$env:ProgramFiles\7-Zip\7z.exe" a "$env:TEMP\Sophia.7z" ".\src\Sophia_Script_for_Windows_11\*"

# Save config with the actual version to a temp folder so as not to change the file in the repo
(Get-Content -Path "Scripts\Building\Launcher\WinGet_SFX_config.txt" -Raw).Replace("SophiaScriptVersion", $Latest_Release_Windows_11) | Set-Content -Path "$env:TEMP\WinGet_SFX_config.txt" -Encoding Ascii -Force

# Create SFX archive: SFX module + config + archive
& "$env:SystemRoot\System32\cmd.exe" /c copy /b "$env:TEMP\7zSD.sfx" + "$env:TEMP\WinGet_SFX_config.txt" + "$env:TEMP\Sophia.7z" $SFX

Remove-Item -Path "$env:TEMP\lzma.7z", "$env:TEMP\7zSD.sfx", "$env:TEMP\Sophia.7z", "$env:TEMP\WinGet_SFX_config.txt" -Force

if (-not (Test-Path -Path $SFX))
{
	Write-Warning -Message "$SFX wasn't created."

	# Exit with a non-zero status to fail the job
	exit 1
}

Get-Item -Path $SFX | Format-List -Property Name, Length
