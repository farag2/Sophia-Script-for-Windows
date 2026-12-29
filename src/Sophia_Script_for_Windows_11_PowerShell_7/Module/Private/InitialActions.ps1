<#
	.SYNOPSIS
	Load the module and private functions, and run initial checks before proceeding to module execution

	.DESCRIPTION
	The preset file only dot-sources this file and calls InitialActions
	Private functions are dot-sourced inside InitialActions, so all of them have to be declared as Global

	.VERSION
	8.2.0

	.DATE
	20.12.2026

	.COPYRIGHT
	(c) 2014—2026 Team Sophia

	.LINK
	https://github.com/farag2/Sophia-Script-for-Windows
#>
function InitialActions
{
	Clear-Host
	$Global:Error.Clear()

	Set-StrictMode -Version Latest

	$Host.UI.RawUI.WindowTitle = "Sophia Script for Windows 11 v8.2.0 (PowerShell 7) | Made with $([System.Char]::ConvertFromUtf32(0x1F497)) of Windows | $([System.Char]0x00A9) Team Sophia, 2014$([System.Char]0x2013)2026"

	# Unblock all files in the script folder by removing the Zone.Identifier alternate data stream with a value of "3"
	Get-ChildItem -Path $PSScriptRoot\..\..\ -File -Recurse -Force | Unblock-File

	# Check whether all files were expanded before running
	$ScriptFiles = [Array]::TrueForAll(@(
		"$PSScriptRoot\..\Localizations\de-DE\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\en-US\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\es-ES\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\fr-FR\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\hu-HU\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\it-IT\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\pl-PL\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\pt-BR\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\ru-RU\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\tr-TR\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\uk-UA\Sophia.psd1",
		"$PSScriptRoot\..\Localizations\zh-CN\Sophia.psd1",

		"$PSScriptRoot\..\Private\Add-Policy.ps1",
		"$PSScriptRoot\..\Private\Get-Hash.ps1",
		"$PSScriptRoot\..\Private\InitialActions.ps1",
		"$PSScriptRoot\..\Private\PostActions.ps1",
		"$PSScriptRoot\..\Private\Remove-Policy.ps1",
		"$PSScriptRoot\..\Private\Send-ConsoleBackspace.ps1",
		"$PSScriptRoot\..\Private\Set-KnownFolderPath.ps1",
		"$PSScriptRoot\..\Private\Set-UserShellFolder.ps1",
		"$PSScriptRoot\..\Private\Show-Menu.ps1",
		"$PSScriptRoot\..\Private\Show-SupportLinks.ps1",
		"$PSScriptRoot\..\Private\WinAPI.ps1",
		"$PSScriptRoot\..\Private\Write-ExtensionKeys.ps1",
		"$PSScriptRoot\..\Private\Write-UserChoice.ps1",

		"$PSScriptRoot\..\Sophia.psm1",
		"$PSScriptRoot\..\SophiaScript.psd1",
		"$PSScriptRoot\..\..\Import-TabCompletion.ps1"

		"$PSScriptRoot\..\Binaries\Microsoft.Windows.SDK.NET.dll",
		"$PSScriptRoot\..\Binaries\WinRT.Runtime.dll"
	),
	[Predicate[string]]{
		param($File)

		Test-Path -Path $File
	})
	if (-not $ScriptFiles)
	{
		Write-Warning -Message "Required files are missing. Please do not download the whole code from the repository, but download the archive from the release page for your system."
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message "https://github.com/farag2/Sophia-Script-for-Windows/releases/latest" -Verbose
		Write-Information -MessageData "" -InformationAction Continue

		Write-Verbose -Message "If you have a question, open an issue on GitHub or ask the community." -Verbose
		Write-Verbose -Message "https://github.com/farag2/Sophia-Script-for-Windows/issues" -Verbose
		Write-Verbose -Message "https://t.me/sophia_chat" -Verbose
		Write-Verbose -Message "https://t.me/sophianews" -Verbose
		Write-Verbose -Message "https://discord.gg/sSryhaEv79" -Verbose

		exit
	}

	# All private functions are dot-sourced below, but this one is needed for the checks that go before
	. "$PSScriptRoot\Show-SupportLinks.ps1"

	# Try to import localizations
	try
	{
		Import-LocalizedData -BindingVariable Global:Localization -UICulture $PSUICulture -BaseDirectory $PSScriptRoot\..\Localizations -FileName Sophia -ErrorAction Stop
	}
	catch
	{
		# If there's no folder with current localization ID ($PSUICulture), then import en-US localization
		Import-LocalizedData -BindingVariable Global:Localization -UICulture en-US -BaseDirectory $PSScriptRoot\..\Localizations -FileName Sophia
	}

	# Check the language mode
	if ($ExecutionContext.SessionState.LanguageMode -ne "FullLanguage")
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message $Localization.UnsupportedLanguageMode
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message "https://learn.microsoft.com/en-us/powershell/module/microsoft.powershell.core/about/about_language_modes" -Verbose
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Check whether the script was run via PowerShell 5.1
	if ($PSVersionTable.PSVersion.Major -ne 7)
	{
		Write-Information -MessageData "" -InformationAction Continue
		$MandatoryPSVersion = (Import-PowerShellDataFile -Path "$PSScriptRoot\..\SophiaScript.psd1").PowerShellVersion
		Write-Warning -Message ($Localization.UnsupportedPowerShell -f $PSVersionTable.PSVersion.Major, $PSVersionTable.PSVersion.Minor, $MandatoryPSVersion)
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Unload and import private functions and module
	Get-ChildItem -Path function: | Where-Object -FilterScript {($_.ScriptBlock.File -match "Sophia_Script_for_Windows") -and ($_.Name -ne "InitialActions")} | Remove-Item -Force
	Remove-Module -Name SophiaScript -Force -ErrorAction Ignore

	Import-Module -Name "$PSScriptRoot\..\SophiaScript.psd1" -Global -PassThru -Force
	Get-ChildItem -Path $PSScriptRoot -Filter *.ps1 -File | Where-Object -FilterScript {$_.Name -ne "InitialActions.ps1"} | ForEach-Object -Process {. $_.FullName}

	# Compile WinAPI types
	Import-WinAPI

	# Checking Windows components: services, WMI providers and Microsoft Defender
	try
	{
		$null = @(
			Get-Service -Name Windefend, SecurityHealthService, wscsvc, wdFilter -ErrorAction Stop
			Get-Service -Name SecurityHealthService -ErrorAction Stop | Start-Service -ErrorAction Stop
			Get-Service -Name SysMain -ErrorAction Stop | Set-Service -StartupType Automatic -PassThru -ErrorAction Stop | Start-Service -ErrorAction Stop

			Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_OperatingSystem -ErrorAction Stop
			Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_Volume -ErrorAction Stop
			Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_ShadowStorage -ErrorAction Stop
			Get-CimInstance -Namespace root/StandardCimv2 -ClassName MSFT_NetAdapter -ErrorAction Stop
			Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_ComputerSystem -ErrorAction Stop | Set-CimInstance -Property @{AutomaticManagedPageFile = $true} -ErrorAction Stop
			Get-CimInstance -Namespace root/CIMV2/mdm/dmmap -ClassName MDM_EnterpriseModernAppManagement_AppManagement01 -ErrorAction Stop

			Get-CimInstance -Namespace root/CIMV2/Security/MicrosoftVolumeEncryption -ClassName Win32_EncryptableVolume -ErrorAction Stop
			Get-CimInstance -Namespace root/Microsoft/Windows/Defender -ClassName MSFT_MpComputerStatus -ErrorAction Stop
			Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Stop
			Get-MpPreference -ErrorAction Stop
		)
	}
	catch
	{
		$Component = if ($_.TargetObject -is [System.ServiceProcess.ServiceController])
		{
			$_.TargetObject.Name
		}
		elseif ($_.TargetObject)
		{
			$_.TargetObject
		}
		else
		{
			$_.InvocationInfo.Line.Replace(" -ErrorAction Stop", "").Trim()
		}

		# Get the exact string where script failed
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message (($Localization.WindowsComponentStabilityDisrupted -f $Component), $Localization.ReinstallWindows -join " ")
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message "https://www.microsoft.com/software-download/windows11" -Verbose
		Write-Information -MessageData "" -InformationAction Continue

		# Display available AVs
		Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct -ErrorAction Ignore

		Show-SupportLinks

		exit
	}

	# Check CPU architecture
	$Processor = Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_Processor

	# 9 is x64 for both Intel and AMD processors
	# https://learn.microsoft.com/en-us/windows/win32/cimwin32prov/win32-processor
	if ($Processor.Architecture -ne 9)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message ($Localization.UnsupportedArchitecture -f $Processor.Caption)
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Check whether the current module version is the latest one
	try
	{
		# https://github.com/farag2/Sophia-Script-for-Windows/blob/main/Sophia_Script_Releases.json
		$Parameters = @{
			Uri                      = "https://raw.githubusercontent.com/farag2/Sophia-Script-for-Windows/main/Sophia_Script_Releases.json"
			UseBasicParsing          = $true
			ConnectionTimeoutSeconds = 5
			OperationTimeoutSeconds  = 90
			Verbose                  = $true
		}
		$LatestRelease = (Invoke-RestMethod @Parameters).Sophia_Script_Windows_11
		$CurrentRelease = (Get-Module -Name SophiaScript).Version.ToString()

		if ([System.Version]$LatestRelease -gt [System.Version]$CurrentRelease)
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Warning -Message ($Localization.NewSophiaScriptFound -f $LatestRelease)
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message "https://github.com/farag2/Sophia-Script-for-Windows/releases/latest" -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Show-SupportLinks

			exit
		}
	}
	catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
	{
		Write-Warning -Message ($Localization.NoConnectionEstablished -f "$($Parameters.Uri)")
		Write-Error -Message ($Localization.NoConnectionEstablished -f "$($Parameters.Uri)") -ErrorAction SilentlyContinue
	}

	# Import PowerShell 5.1 modules
	try ###
	{
		Import-Module -Name Microsoft.PowerShell.Management, PackageManagement, Appx, DISM -UseWindowsPowerShell -Force -WarningAction SilentlyContinue -ErrorAction Stop
	}
	catch
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message $Localization.PowerShellImportFailed
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Extract localized "Browse" string from %SystemRoot%\System32\shell32.dll
	$Global:Browse = [WinAPI.GetStrings]::GetString(9015)
	# Extract localized "&No" string from %SystemRoot%\System32\shell32.dll
	$Global:No = [WinAPI.GetStrings]::GetString(33232).Replace("&", "")
	# Extract localized "&Yes" string from %SystemRoot%\System32\shell32.dll
	$Global:Yes = [WinAPI.GetStrings]::GetString(33224).Replace("&", "")
	$Global:KeyboardArrows = $Localization.KeyboardArrows -f [System.Char]::ConvertFromUtf32(0x2191), [System.Char]::ConvertFromUtf32(0x2193)
	# Extract localized "Skip" string from %SystemRoot%\System32\shell32.dll
	$Global:Skip = [WinAPI.GetStrings]::GetString(16956)

	# Check whether the logged-in user is an admin
	$CurrentUserName = (Get-Process -Id $PID -IncludeUserName).UserName | Split-Path -Leaf
	# Take explorer.exe from the current session only
	$SessionId = (Get-Process -Id $PID).SessionId
	$LoginUserName = (Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_Process -Filter "Name = 'explorer.exe' AND SessionId = $SessionId" | Invoke-CimMethod -MethodName GetOwner | Select-Object -First 1).User
	# Skip the check if explorer.exe is not running or its owner cannot be determined
	if ($LoginUserName -and ($CurrentUserName -ne $LoginUserName))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message ($Localization.LoggedInUserNotAdmin -f $LoginUserName, $CurrentUserName)
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Check whether the script was run in PowerShell ISE or VS Code
	if (($Host.Name -match "ISE") -or ($env:TERM_PROGRAM -eq "vscode"))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message ($Localization.UnsupportedHost -f $Host.Name.Replace("Host", "").Trim())
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Check whether Windows was broken by 3rd party harmful tweakers, trojans, or custom Windows images
	$Tweakers = @{
		# https://www.youtube.com/GHOSTSPECTRE
		"Ghost Toolbox"  = Test-Path -Path "$env:SystemRoot\System32\migwiz\dlmanifests\run.ghost.cmd"
		# https://win10tweaker.ru
		"Win 10 Tweaker" = Test-Path -Path "HKCU:\Software\Win 10 Tweaker"
		# https://revi.cc
		"Revision Tool"  = Test-Path -Path "${env:ProgramFiles(x86)}\Revision Tool"
		# https://github.com/Atlas-OS/Atlas
		AtlasOS          = Test-Path -Path "$env:SystemRoot\AtlasModules"
		# https://boosterx.ru
		BoosterX         = Test-Path -Path "$env:ProgramFiles\GameModeX\GameModeX.exe"
		# https://www.youtube.com/watch?v=5NBqbUUB1Pk
		WinClean         = Test-Path -Path "$env:ProgramFiles\WinClean Plus Apps"
		# https://pc-np.com
		PCNP             = Test-Path -Path "HKCU:\Software\PCNP"
		# https://www.reddit.com/r/TronScript/
		Tron             = Test-Path -Path "$env:SystemDrive\logs\tron"
		# https://crystalcry.ru
		CrystalCry       = Test-Path -Path "HKLM:\SOFTWARE\CrystalCry"
		# https://github.com/es3n1n/defendnot
		defendnot        = Test-Path -Path "$env:SystemRoot\System32\Tasks\defendnot"
		# https://github.com/zoicware/RemoveWindowsAI
		RemoveWindowsAI  = Test-Path -Path "HKLM:\SOFTWARE\RemoveWindowsAI"
		# https://forum.ru-board.com/topic.cgi?forum=62&topic=30617&start=1600#14
		AutoSettingsPS   = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows Defender\Exclusions\Paths" -Name *AutoSettingsPS* -ErrorAction Ignore
		# https://forum.ru-board.com/topic.cgi?forum=5&topic=50519
		"Modern Tweaker" = Get-ItemProperty -Path "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache" -Name *ModernTweaker* -ErrorAction Ignore
	}
	foreach ($Tweaker in $Tweakers.Keys)
	{
		if ($Tweakers[$Tweaker])
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Warning -Message (($Localization.HarmfulTweakerFound -f $Tweaker), $Localization.ReinstallWindows -join " ")
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message "https://www.microsoft.com/software-download/windows11" -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Show-SupportLinks

			exit
		}
	}

	# Check whether the Microsoft Store or Windows Feature Experience Pack was removed
	@("Microsoft.WindowsStore", "MicrosoftWindows.Client.CBS") | ForEach-Object -Process {
		if (-not (Get-AppxPackage -Name $_))
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Warning -Message (($Localization.UWPComponentsMissing -f $_), $Localization.ReinstallWindows -join " ")
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message "https://www.microsoft.com/software-download/windows11" -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Show-SupportLinks

			exit
		}
	}

	#region Defender checks
	# Check whether necessary Microsoft Defender components exist
	$DefenderFiles = @(
		"$env:SystemRoot\System32\smartscreen.exe",
		"$env:SystemRoot\System32\SecurityHealthSystray.exe",
		"$env:SystemRoot\System32\CompatTelRunner.exe"
	)
	$DefenderFiles | ForEach-Object -Process {
		if (-not (Test-Path -Path $_))
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Warning -Message (($Localization.DefenderComponentsMissing -f $_), $Localization.ReinstallWindows -join " ")
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message "https://www.microsoft.com/software-download/windows11" -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Show-SupportLinks

			exit
		}
	}

	# Check whether Microsoft Defender is a default AV
	# AMRunningMode is "Normal" only if Defender is the active AV. Otherwise it is "Passive Mode", "SxS Passive Mode" or "EDR Block Mode"
	$AMRunningMode = (Get-CimInstance -Namespace root/Microsoft/Windows/Defender -ClassName MSFT_MpComputerStatus).AMRunningMode -eq "Normal"

	# Check whether there's a turned on third-party AV. {D68DDC3A-831F-4fae-9E44-DA132C1ACF46} is Microsoft Defender
	# Bits 12-15 of productState are WSC_SECURITY_PRODUCT_STATE: 0 is off, 1 is on, 2 is snoozed, 3 is expired
	$ThirdPartyAV = Get-CimInstance -Namespace root/SecurityCenter2 -ClassName AntiVirusProduct | Where-Object -FilterScript {
		($_.instanceGuid -ne "{D68DDC3A-831F-4fae-9E44-DA132C1ACF46}") -and (($_.productState -band 0xF000) -eq 0x1000)
	}

	$Global:DefenderDefaultAV = $AMRunningMode -and (-not $ThirdPartyAV)

	# Check whether Controlled Folder Access is enabled
	if ((Get-MpPreference).EnableControlledFolderAccess -eq 1)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message $Localization.DisableControlledFolderAccess
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		Start-Process -FilePath "windowsdefender://RansomwareProtection"

		exit
	}
	#endregion Defender checks

	# Secure Boot and its certificates exist only on UEFI. A computer that boots in Legacy BIOS mode is only warned, and nothing is changed there
	# The check goes before the ones that ask to restart: a PC with a converted drive doesn't start after a restart until CSM is turned off
	if ($env:firmware_type -eq "Legacy")
	{
		# The drive may be already converted to GPT, while CSM isn't turned off yet
		# The boot loader can be on another drive that is still MBR: Windows starts from there, and nothing has been converted
		$Disks = Get-Disk -ErrorAction Ignore
		$SystemDriveGPT = ($Disks | Where-Object -FilterScript {$_.IsBoot -and ($_.PartitionStyle -eq "GPT")}) -and (-not ($Disks | Where-Object -FilterScript {$_.IsSystem -and ($_.PartitionStyle -eq "MBR")}))

		# Read from the SMBIOS tables whether the motherboard supports UEFI. It stays $null if the motherboard doesn't tell it
		# https://www.dmtf.org/standards/smbios
		$UEFISupported = $null
		[byte[]]$SMBIOS = (Get-CimInstance -Namespace root/WMI -ClassName MSSmBios_RawSMBiosTables -ErrorAction Ignore | Select-Object -First 1).SMBiosData
		$Offset = 0
		# Every structure starts with its type and its length. Type 127 closes the tables
		while ((($Offset + 4) -le $SMBIOS.Count) -and ($SMBIOS[$Offset] -ne 127) -and ($SMBIOS[$Offset + 1] -ge 4))
		{
			# Type 0 is "BIOS Information". Bit 3 of the byte 0x13 is "UEFI Specification is supported"
			if ($SMBIOS[$Offset] -eq 0)
			{
				if (($SMBIOS[$Offset + 1] -gt 0x13) -and (($Offset + 0x13) -lt $SMBIOS.Count))
				{
					$UEFISupported = ($SMBIOS[$Offset + 0x13] -band 8) -ne 0
				}

				break
			}

			# The strings of a structure go after it and end with two zeros
			$Offset += $SMBIOS[$Offset + 1]
			while ((($Offset + 1) -lt $SMBIOS.Count) -and (($SMBIOS[$Offset] -ne 0) -or ($SMBIOS[$Offset + 1] -ne 0)))
			{
				$Offset++
			}
			$Offset += 2
		}

		Write-Information -MessageData "" -InformationAction Continue
		if ($SystemDriveGPT)
		{
			Write-Warning -Message $Localization.LegacyBootConverted
			Write-Error -Message $Localization.LegacyBootConverted -ErrorAction SilentlyContinue
		}
		elseif ($UEFISupported -eq $false)
		{
			Write-Warning -Message $Localization.LegacyBootWithoutUEFI
			Write-Error -Message $Localization.LegacyBootWithoutUEFI -ErrorAction SilentlyContinue
		}
		else
		{
			Write-Warning -Message $Localization.LegacyBoot
			Write-Error -Message $Localization.LegacyBoot -ErrorAction SilentlyContinue
			Write-Verbose -Message "https://learn.microsoft.com/windows/deployment/mbr-to-gpt" -Verbose
			Write-Error -Message "https://learn.microsoft.com/windows/deployment/mbr-to-gpt" -ErrorAction SilentlyContinue
		}
	}

	# Check for a pending reboot. Windows Update and component servicing are checked apart to name the reason
	# Windows Update installed updates that need a restart
	$UpdatesPending = [Array]::Exists(@(
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired",
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\PostRebootReporting"
	),
	[Predicate[string]]{
		param($PendingAction)

		Test-Path -Path $PendingAction
	})
	# Component servicing installed or removed Windows components (features, language packs, system packages) that need a restart.
	# Windows Update installs updates through component servicing too, so updates are named first
	$ComponentsPending = [Array]::Exists(@(
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending",
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootInProgress",
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\PackagesPending"
	),
	[Predicate[string]]{
		param($PendingAction)

		Test-Path -Path $PendingAction
	})
	if ($UpdatesPending -or $ComponentsPending)
	{
		Write-Information -MessageData "" -InformationAction Continue
		if ($UpdatesPending)
		{
			Write-Warning -Message $Localization.RebootPendingUpdates
		}
		else
		{
			Write-Warning -Message $Localization.RebootPendingComponents
		}
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		exit
	}

	# Windows 11 Pro
	$WINDOWS_LONG = [WinAPI.Winbrand]::BrandingFormatString("%WINDOWS_LONG%")
	if (($WINDOWS_LONG -notmatch "Windows 11") -or ($WINDOWS_LONG -match "LTSC"))
	{
		Write-Information -MessageData "" -InformationAction Continue
		# e.g. 26H2
		$DisplayVersion = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion" -Name DisplayVersion

		Write-Warning -Message ($Localization.WrongSophiaScriptVersion -f $WINDOWS_LONG, $DisplayVersion)
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		# Receive updates for other Microsoft products when you update Windows
		New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name AllowMUUpdateService -PropertyType DWord -Value 1 -Force

		# Check for updates
		& "$env:SystemRoot\System32\UsoClient.exe" StartInteractiveScan

		exit
	}

	# Check whether current terminal is Windows Terminal
	if ($env:WT_SESSION)
	{
		# Get parent process
		$ParentProcessID = (Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_Process -Filter "ProcessID=$PID").ParentProcessID
		$ParentProcess = Get-Process -Id $ParentProcessID -ErrorAction Ignore

		if ($ParentProcess -and ($ParentProcess.Name -eq "WindowsTerminal"))
		{
			$FileVersionInfo = $ParentProcess.MainModule.FileVersionInfo

			# Check whether Windows Terminal version is 1.24 or higher
			if ($FileVersionInfo -and ([System.Version]::new($FileVersionInfo.FileMajorPart, $FileVersionInfo.FileMinorPart) -lt [System.Version]"1.24"))
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Warning -Message $Localization.UpdateWindowsTerminal
				Write-Information -MessageData "" -InformationAction Continue

				Show-SupportLinks

				Start-Process -FilePath "ms-windows-store://pdp/?productid=9N0DX20HK701"

				# Check for UWP apps updates
				Get-CimInstance -Namespace root/CIMV2/mdm/dmmap -ClassName MDM_EnterpriseModernAppManagement_AppManagement01 -ErrorAction Ignore | Invoke-CimMethod -MethodName UpdateScanMethod

				exit
			}
		}
	}

	# Check whether Windows build is the latest one
	try
	{
		# https://github.com/farag2/Sophia-Script-for-Windows/blob/main/Windows_Builds.json
		$Parameters = @{
			Uri                      = "https://raw.githubusercontent.com/farag2/Sophia-Script-for-Windows/main/Windows_Builds.json"
			UseBasicParsing          = $true
			ConnectionTimeoutSeconds = 5
			OperationTimeoutSeconds  = 90
			Verbose                  = $true
		}
		$Response = Invoke-RestMethod @Parameters

		$LatestSupportedMinorBuild = $Response.Windows_11_Minor
		$LatestSupportedMajorBuild = $Response.Windows_11_Major
	}
	catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
	{
		# https://learn.microsoft.com/en-us/windows/release-health/windows11-release-information
		$LatestSupportedMinorBuild = 10248
		$LatestSupportedMajorBuild = 26300

		Write-Warning -Message ($Localization.NoConnectionEstablished -f "$($Parameters.Uri)")
		Write-Error -Message ($Localization.NoConnectionEstablished -f "$($Parameters.Uri)") -ErrorAction SilentlyContinue
	}

	# Windows 11 Pro
	$WINDOWS_LONG = [WinAPI.Winbrand]::BrandingFormatString("%WINDOWS_LONG%")
	# Check Windows major and minor build versions
	$CurrentVersion = Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion"
	$DisplayVersion = $CurrentVersion.DisplayVersion
	$CurrentBuild   = [int]$CurrentVersion.CurrentBuild
	$UBR            = [int]$CurrentVersion.UBR

	if (($CurrentBuild -lt $LatestSupportedMajorBuild) -or (($CurrentBuild -eq $LatestSupportedMajorBuild) -and ($UBR -lt $LatestSupportedMinorBuild)))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message ($Localization.UpdateWindowsBuild -f $LatestSupportedMajorBuild, $LatestSupportedMinorBuild, $WINDOWS_LONG, $DisplayVersion, $CurrentBuild, $UBR)
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		# Receive updates for other Microsoft products when you update Windows
		New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name AllowMUUpdateService -PropertyType DWord -Value 1 -Force

		# Check for UWP apps updates
		Get-CimInstance -Namespace root/CIMV2/mdm/dmmap -ClassName MDM_EnterpriseModernAppManagement_AppManagement01 | Invoke-CimMethod -MethodName UpdateScanMethod

		# Check for updates
		& "$env:SystemRoot\System32\UsoClient.exe" StartInteractiveScan

		# Open the "Windows Update" page
		Start-Process -FilePath "ms-settings:windowsupdate"

		# If Windows doesn't find updates or cannot install them, Windows Update can be repaired
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message $Localization.RepairWindowsUpdateRequest -Verbose

		do
		{
			$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

			switch ($Choice)
			{
				$Yes
				{
					# The policies are read from Registry.pol when the first of them is removed
					$Global:RegistryPolicies = $null

					Repair-WindowsUpdate

					# The script stops here, so the removed policies are written to Registry.pol the way PostActions does it
					if ($Global:RegistryPolicies -and ($Global:RegistryPolicies.Count -gt 0))
					{
						$MachineChanged = [WinAPI.RegistryPolicy]::Write("$env:SystemRoot\System32\GroupPolicy\Machine\Registry.pol", $Global:RegistryPolicies.Computer)
						$UserChanged    = [WinAPI.RegistryPolicy]::Write("$env:SystemRoot\System32\GroupPolicy\User\Registry.pol", $Global:RegistryPolicies.User)
						if ($MachineChanged -or $UserChanged)
						{
							[WinAPI.RegistryPolicy]::UpdateGptIni("$env:SystemRoot\System32\GroupPolicy\gpt.ini", $MachineChanged, $UserChanged)
						}
					}
				}
				$No {}
				$KeyboardArrows {}
			}
		}
		until ($Choice -ne $KeyboardArrows)

		exit
	}

	# Check whether the hosts file has entries for Microsoft or GitHub sites: Windows Update, Microsoft Store, and downloads may not work because of them
	# Any other entry, added by an antivirus or by the user, is left alone
	$WatchedDomains = @(
		"microsoft.com", "windowsupdate.com", "windows.com", "windows.net", "live.com", "msftconnecttest.com", "msftncsi.com",
		"aka.ms", "sfx.ms", "visualstudio.com", "xboxlive.com", "msedge.net", "azureedge.net",
		"github.com", "githubusercontent.com"
	)
	$HostsEntries = Get-Content -Path "$env:SystemRoot\System32\drivers\etc\hosts" -Force | ForEach-Object -Process {
		# A line is an address and the names it is given to. What stands after "#" is a comment
		($_ -split "#")[0].Trim() -split "\s+" | Select-Object -Skip 1
	} | Where-Object -FilterScript {
		$HostName = $_
		$WatchedDomains | Where-Object -FilterScript {($HostName -eq $_) -or ($HostName -like "*.$_")}
	} | Select-Object -Unique
	if ($HostsEntries)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message $Localization.HostsEntriesFound -Verbose
		# Show the hosts that were found
		Write-Verbose -Message ($HostsEntries -join ", ") -Verbose

		do
		{
			$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

			switch ($Choice)
			{
				$Yes
				{
					continue
				}
				$No
				{
					Invoke-Item -Path "$env:SystemRoot\System32\drivers\etc"

					Show-SupportLinks

					exit
				}
				$KeyboardArrows {}
			}
		}
		until ($Choice -ne $KeyboardArrows)
	}

	# Check whether the Unified Write Filter (UWF) protects the system drive: Windows drops everything written there, the registry too, at the next restart
	# The filter is an optional feature of the Enterprise, Education, and IoT Enterprise editions. Without it Windows has no such classes
	$UWFFilter = Get-CimInstance -Namespace root/StandardCimv2/embedded -ClassName UWF_Filter -ErrorAction Ignore | Where-Object -FilterScript {$_.CurrentEnabled}
	# Every drive is there twice: as it is now, and as it is going to be after the restart
	$UWFVolume = Get-CimInstance -Namespace root/StandardCimv2/embedded -ClassName UWF_Volume -ErrorAction Ignore | Where-Object -FilterScript {$_.CurrentSession -and $_.Protected -and ($_.DriveLetter -eq $env:SystemDrive)}
	if ($UWFFilter -and $UWFVolume)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message $Localization.SystemDriveProtectedUWF

		do
		{
			$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

			switch ($Choice)
			{
				$Yes
				{
					continue
				}
				$No
				{
					exit
				}
				$KeyboardArrows {}
			}
		}
		until ($Choice -ne $KeyboardArrows)
	}

	# Check whether BitLocker drive encryption is off, despite drive is encrypted
	# A drive with key protectors has BitLocker set up, and its protection is only suspended: decrypting it is not offered
	if (Get-BitLockerVolume -MountPoint $env:SystemDrive | Where-Object -FilterScript {($_.ProtectionStatus -eq "Off") -and ($_.VolumeStatus -eq "FullyEncrypted") -and (-not $_.KeyProtector)})
	{
		Clear-Host

		Write-Warning -Message $Localization.SystemDriveEncryptedBitLockerDisabled
		Write-Verbose -Message "https://www.neowin.net/guides/how-to-remove-bitlocker-drive-encryption-in-windows-11/" -Verbose
		Write-Error -Message "https://www.neowin.net/guides/how-to-remove-bitlocker-drive-encryption-in-windows-11/" -ErrorAction SilentlyContinue

		do
		{
			$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

			switch ($Choice)
			{
				$Yes
				{
					try
					{
						Disable-BitLocker -MountPoint $env:SystemDrive -ErrorAction Stop
					}
					catch
					{
						# Windows cannot decrypt a drive whose size was changed until the PC is restarted
						Write-Information -MessageData "" -InformationAction Continue
						Write-Warning -Message $_.Exception.Message
						Write-Warning -Message $Localization.RestartWarning
						Write-Error -Message $_.Exception.Message -ErrorAction SilentlyContinue
					}
				}
				$No
				{
					continue
				}
				$KeyboardArrows {}
			}
		}
		until ($Choice -ne $KeyboardArrows)
	}

	# Secure Boot and its certificates exist only on UEFI. Legacy BIOS mode has been already checked above
	if ($env:firmware_type -ne "Legacy")
	{
		# Check whether Secure Boot is enabled and UEFI has the latest certificates installed
		try
		{
			$SecureBootEnabled = Confirm-SecureBootUEFI
		}
		catch
		{
			$SecureBootEnabled = $false
		}

		if ($SecureBootEnabled)
		{
			try
			{
				$DbContainsCA2023 = [System.Text.Encoding]::ASCII.GetString((Get-SecureBootUEFI -Name db -ErrorAction Stop).Bytes) -match "Windows UEFI CA 2023"
			}
			catch
			{
				$DbContainsCA2023 = $false
			}

			if (-not $DbContainsCA2023)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message $Localization.UpdateUEFICertificates -Verbose
				Write-Error -Message $Localization.UpdateUEFICertificates -ErrorAction SilentlyContinue

				Write-Information -MessageData "" -InformationAction Continue
				Write-Warning -Message "https://techcommunity.microsoft.com/blog/windows-itpro-blog/updating-microsoft-secure-boot-keys/4055324"
				Write-Warning -Message "https://techcommunity.microsoft.com/blog/hardware-dev-center/signing-with-the-new-2023-microsoft-uefi-certificates-what-submitters-need-to-kn/4455787"

				do
				{
					$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

					switch ($Choice)
					{
						$Yes
						{
							Write-Information -MessageData "" -InformationAction Continue
							Write-Error -Message "https://techcommunity.microsoft.com/blog/windows-itpro-blog/updating-microsoft-secure-boot-keys/4055324" -ErrorAction SilentlyContinue
							Write-Error -Message "https://techcommunity.microsoft.com/blog/hardware-dev-center/signing-with-the-new-2023-microsoft-uefi-certificates-what-submitters-need-to-kn/4455787" -ErrorAction SilentlyContinue

							Start-Process -FilePath "https://techcommunity.microsoft.com/blog/windows-itpro-blog/updating-microsoft-secure-boot-keys/4055324"
							Start-Process -FilePath "https://techcommunity.microsoft.com/blog/hardware-dev-center/signing-with-the-new-2023-microsoft-uefi-certificates-what-submitters-need-to-kn/4455787"
						}
						$No
						{
							continue
						}
						$KeyboardArrows {}
					}
				}
				until ($Choice -ne $KeyboardArrows)
			}
		}
		else
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message $Localization.EnableSecureBoot -Verbose
			Write-Error -Message $Localization.EnableSecureBoot -ErrorAction SilentlyContinue
			Write-Verbose -Message "https://support.microsoft.com/en-us/windows/security/devicesecurity/windows-11-and-secure-boot" -Verbose
			Write-Error -Message "https://support.microsoft.com/en-us/windows/security/devicesecurity/windows-11-and-secure-boot" -ErrorAction SilentlyContinue
		}
	}

	# If you do not use old applications, there's no need to force old applications based on legacy .NET Framework 2.0, 3.0, or 3.5 to use .NET Framework 4.8.1
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\.NETFramework, HKLM:\SOFTWARE\Wow6432Node\Microsoft\.NETFramework -Name OnlyUseLatestCLR -Force -ErrorAction Ignore

	# Policies are read from Registry.pol by the first Add-Policy or Remove-Policy call, changed in memory, and written back in PostActions
	$Global:RegistryPolicies = $null

	# Save all opened folders in order to restore them after File Explorer restart
	$Global:OpenedFolders = {(New-Object -ComObject Shell.Application).Windows() | ForEach-Object -Process {$_.Document.Folder.Self.Path}}.Invoke()

	Clear-Host

	# https://patorjk.com/software/taag/#p=display&f=Tmplr
	Write-Information -MessageData "┌┐    ┐ ·    ┌┐   ·     ┌      ┐ ┌·   ┐ " -InformationAction Continue
	Write-Information -MessageData "└┐┌┐┌┐├┐┐┌┐  └┐┌┌┐┐┌┐┼  ┼┌┐┌┐  │││┐┌┐┌┤┌┐┐┌┌┌" -InformationAction Continue
	Write-Information -MessageData "└┘└┘├┘┘└└└┴  └┘└┘ └├┘└  ┘└┘┘   └┴┘└┘└└┴└┘└┴┘┘" -InformationAction Continue
	Write-Information -MessageData "    ┘              ┘                   " -InformationAction Continue

	Show-SupportLinks

	Write-Information -MessageData "" -InformationAction Continue
	Write-Verbose -Message $Localization.DonateToastTitle -Verbose
	Write-Verbose -Message "https://ko-fi.com/farag" -Verbose
	Write-Information -MessageData "" -InformationAction Continue

	# Display a warning message about whether a user has customized the preset file
	# Get the full path to a preset (e.g. Sophia.ps1) regardless of how it was named
	$PresetPath = ((Get-PSCallStack).Position | Where-Object -FilterScript {($_.Text -match "InitialActions") -and ($_.Text -notmatch "Get-PSCallStack")} | Select-Object -First 1).File
	# e.g. Sophia.ps1
	$PresetName = Split-Path -Path $PresetPath -Leaf

	# Do not ask if the function was called from Import-TabCompletion.ps1: there is no preset file to customize
	if ($PresetName -ne "Import-TabCompletion.ps1")
	{
		Write-Verbose -Message ($Localization.CheckSophiaScriptPreset -f $PresetName) -Verbose

		do
		{
			$Choice = Show-Menu -Menu @($Yes, $No) -Default 2

			switch ($Choice)
			{
				$Yes
				{
					continue
				}
				$No
				{
					Invoke-Item -Path $PresetPath

					Write-Verbose -Message "https://github.com/farag2/Sophia-Script-for-Windows#how-to-use" -Verbose

					Show-SupportLinks

					exit
				}
				$KeyboardArrows {}
			}
		}
		until ($Choice -ne $KeyboardArrows)
	}
}
