<#
	.SYNOPSIS
	Sophia Script for Windows is the most advanced PowerShell module on GitHub for fine-tuning Windows

	.VERSION
	8.2.0

	.DATE
	20.12.2026

	.COPYRIGHT
	(c) 2014—2026 Team Sophia

	.NOTES
	Supports Windows 11 26H2+ Home/Pro/Enterprise

	.LINK GitHub
	https://github.com/farag2/Sophia-Script-for-Windows

	.LINK Telegram
	https://t.me/sophianews
	https://t.me/sophia_chat

	.LINK Discord
	https://discord.gg/sSryhaEv79

	.DONATE
	https://ko-fi.com/farag

	.NOTES
	https://forum.ru-board.com/topic.cgi?forum=62&topic=30617#15
	https://habr.com/companies/skillfactory/articles/553800/
	https://forums.mydigitallife.net/threads/powershell-sophia-script-for-windows-6-0-4-7-0-4-2026.81675/page-21
	https://www.reddit.com/r/PowerShell/comments/go2n5v/powershell_script_setup_windows_10/

	.LINK
	https://github.com/farag2
	https://github.com/Inestic
	https://github.com/lowl1f3
#>

#region Protection
# Enable script logging. The log will be recorded into the script root folder
# To stop logging just close the console or type "Stop-Transcript"
function Logging
{
	$TranscriptFilename = "Log-$((Get-Date).ToString("dd.MM.yyyy-HH-mm"))"
	Start-Transcript -Path "$PSScriptRoot\..\$TranscriptFilename.txt" -Force
}

# Create restore point for the system drive
function CreateRestorePoint
{
	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore" -Name DisableSR, DisableConfig -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore" -Name DisableSR
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows NT\SystemRestore" -Name DisableConfig

	try
	{
		Get-Service -Name VSS, swprv -ErrorAction Stop | Where-Object -FilterScript {$_.StartType -eq "Disabled"} | Set-Service -StartupType Manual -ErrorAction Stop
	}
	catch
	{
		# Set-Service and Start-Service pass the service object, Get-Service passes the name, other cmdlets may pass nothing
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

		Show-SupportLinks

		# Stop silently: "exit" would close the console if the function was called via Import-TabCompletion.ps1
		throw [System.Management.Automation.PipelineStoppedException]::new()
	}

	# Check whether system protection is turned on
	$SystemDriveUniqueID = (Get-Volume | Where-Object -FilterScript {$_.DriveLetter -eq "$($env:SystemDrive[0])"}).UniqueID
	$SystemProtection = $null
	if ($SystemDriveUniqueID)
	{
		$SystemProtection = ((Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SPP\Clients" -ErrorAction Ignore)."{09F7EDC5-294E-4180-AF6A-FB0E6A0E9513}") | Where-Object -FilterScript {$_ -match [regex]::Escape($SystemDriveUniqueID)}
	}

	# System protection is turned off
	if (-not $SystemProtection)
	{
		# Turn System protection on
		Enable-ComputerRestore -Drive $env:SystemDrive
	}

	# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
	Write-Information -MessageData "" -InformationAction Continue
	Write-Verbose -Message ($Localization.CreatingRestorePoint, ([WinAPI.GetStrings]::GetString(12612)) -join " ") -Verbose

	# Never skip creating a restore point
	New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name SystemRestorePointCreationFrequency -PropertyType DWord -Value 0 -Force
	Checkpoint-Computer -Description "Sophia Script for Windows" -RestorePointType MODIFY_SETTINGS
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" -Name SystemRestorePointCreationFrequency -Force -ErrorAction Ignore
}
#endregion Protection

#region Privacy & Telemetry

<#
	.SYNOPSIS
	The Connected User Experiences and Telemetry (DiagTrack) service

	.PARAMETER Disable
	Disable the Connected User Experiences and Telemetry (DiagTrack) service, and block connection for the Unified Telemetry Client Outbound Traffic

	.PARAMETER Enable
	Enable the Connected User Experiences and Telemetry (DiagTrack) service, and allow connection for the Unified Telemetry Client Outbound Traffic

	.EXAMPLE
	DiagTrackService -Disable

	.EXAMPLE
	DiagTrackService -Enable

	.NOTES
	Disabling the "Connected User Experiences and Telemetry" service (DiagTrack) may prevent you from getting XBOX achievements and affect Feedback Hub

	.NOTES
	Machine-wide
#>
function DiagTrackService
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	if (-not (Get-Service -Name DiagTrack -ErrorAction Ignore))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.WindowsServiceNotFound -f "DiagTrack"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.WindowsServiceNotFound -f "DiagTrack"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			# Connected User Experiences and Telemetry
			# Disabling the "Connected User Experiences and Telemetry" service (DiagTrack) may prevent you from getting XBOX achievements and affect Feedback Hub
			Get-Service -Name DiagTrack | Stop-Service -Force -PassThru
			Get-Service -Name DiagTrack | Set-Service -StartupType Disabled -PassThru

			# Block connection for the Unified Telemetry Client Outbound Traffic
			Get-NetFirewallRule -Group DiagTrack -ErrorAction Ignore | Set-NetFirewallRule -Enabled True -Action Block
		}
		"Enable"
		{
			# Connected User Experiences and Telemetry
			Get-Service -Name DiagTrack | Set-Service -StartupType Automatic
			Get-Service -Name DiagTrack | Start-Service

			# Allow connection for the Unified Telemetry Client Outbound Traffic
			Get-NetFirewallRule -Group DiagTrack -ErrorAction Ignore | Set-NetFirewallRule -Enabled True -Action Allow
		}
	}
}

<#
	.SYNOPSIS
	Diagnostic data

	.PARAMETER Minimal
	Set the diagnostic data collection to minimum

	.PARAMETER Default
	Set the diagnostic data collection to default

	.EXAMPLE
	DiagnosticDataLevel -Minimal

	.EXAMPLE
	DiagnosticDataLevel -Default

	.NOTES
	Machine-wide
#>
function DiagnosticDataLevel
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Minimal"
		)]
		[switch]
		$Minimal,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	if (-not (Test-Path -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection))
	{
		New-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Force
	}
	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack -Force
	}

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name AllowTelemetry -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name AllowTelemetry

	switch ($PSCmdlet.ParameterSetName)
	{
		"Minimal"
		{
			$EditionID = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").EditionID
			if (($EditionID -match "Enterprise") -or ($EditionID -match "Education"))
			{
				# Diagnostic data off
				New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name AllowTelemetry -PropertyType DWord -Value 0 -Force
			}
			else
			{
				# Send required diagnostic data
				New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name AllowTelemetry -PropertyType DWord -Value 1 -Force
			}

			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name MaxTelemetryAllowed -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack -Name ShowedToastAtLevel -PropertyType DWord -Value 1 -Force
		}
		"Default"
		{
			# Optional diagnostic data
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name MaxTelemetryAllowed -PropertyType DWord -Value 3 -Force
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name AllowTelemetry -PropertyType DWord -Value 3 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack -Name ShowedToastAtLevel -PropertyType DWord -Value 3 -Force
		}
	}
}

<#
	.SYNOPSIS
	Windows Error Reporting

	.PARAMETER Disable
	Turn off Windows Error Reporting

	.PARAMETER Enable
	Turn on Windows Error Reporting

	.EXAMPLE
	ErrorReporting -Disable

	.EXAMPLE
	ErrorReporting -Enable

	.NOTES
	Machine-wide
#>
function ErrorReporting
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	if (-not (Get-Service -Name WerSvc -ErrorAction Ignore))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Warning -Message (($Localization.WindowsComponentStabilityDisrupted -f $([WinAPI.GetStrings]::GetIndirectString("@%SystemRoot%\System32\wersvc.dll,-100"))), $Localization.ReinstallWindows -join " ")
		Write-Information -MessageData "" -InformationAction Continue

		Write-Verbose -Message "https://www.microsoft.com/software-download/windows11" -Verbose
		Write-Information -MessageData "" -InformationAction Continue

		Show-SupportLinks

		# Do not write policies back to Registry.pol
		$Global:RegistryPolicies = $null

		# Stop silently: "exit" would close the console if the function was called via Import-TabCompletion.ps1
		throw [System.Management.Automation.PipelineStoppedException]::new()
	}

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting", "HKCU:\Software\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting" -Name DoReport -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled
	Remove-Policy -Scope User -Path "Software\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting" -Name DoReport

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			Get-ScheduledTask -TaskName QueueReporting -ErrorAction Ignore | Disable-ScheduledTask
			Get-Service -Name WerSvc | Stop-Service -Force -PassThru
			Get-Service -Name WerSvc | Set-Service -StartupType Disabled -PassThru
			Disable-WindowsErrorReporting
		}
		"Enable"
		{
			Get-ScheduledTask -TaskName QueueReporting -ErrorAction Ignore | Enable-ScheduledTask
			Get-Service -Name WerSvc | Set-Service -StartupType Manual -PassThru
			Get-Service -Name WerSvc | Start-Service -PassThru
			Enable-WindowsErrorReporting
		}
	}
}

<#
	.SYNOPSIS
	Recommended troubleshooter preferences

	.PARAMETER Automatically
	Run troubleshooters automatically, then notify me

	.PARAMETER Default
	Ask me before running troubleshooters

	.EXAMPLE
	RecommendedTroubleshooting -Automatically

	.EXAMPLE
	RecommendedTroubleshooting -Default

	.NOTES
	For this feature to work, the diagnostic data level will be set to "Optional diagnostic data", and Windows Error Reporting will be turned on

	.NOTES
	Machine-wide
#>
function RecommendedTroubleshooting
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Automatically"
		)]
		[switch]
		$Automatically,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	if (-not (Get-Service -Name WerSvc -ErrorAction Ignore))
	{
		$WerSvc = [WinAPI.GetStrings]::GetIndirectString("@%SystemRoot%\System32\wersvc.dll,-100")

		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.WindowsComponentStabilityDisrupted -f $WerSvc), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.WindowsComponentStabilityDisrupted -f $WerSvc), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# The function sets the diagnostic data level and turns on Windows Error Reporting: tell if that changes what other functions have set
	$ChangedFunctions = @()
	if ([Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection", "MaxTelemetryAllowed", $null) -eq 1)
	{
		$ChangedFunctions += "DiagnosticDataLevel"
	}
	if ((Get-Service -Name WerSvc).StartType -eq "Disabled")
	{
		$ChangedFunctions += "ErrorReporting"
	}
	if ($ChangedFunctions)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -Verbose
		Write-Error -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -ErrorAction SilentlyContinue
	}

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name AllowTelemetry -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name AllowTelemetry

	if (-not (Test-Path -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection))
	{
		New-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Force
	}
	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack -Force
	}
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name MaxTelemetryAllowed -PropertyType DWord -Value 3 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection -Name AllowTelemetry -PropertyType DWord -Value 3 -Force
	New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Diagnostics\DiagTrack -Name ShowedToastAtLevel -PropertyType DWord -Value 3 -Force

	# Turn on Windows Error Reporting
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting", "HKCU:\Software\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting" -Name DoReport -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled
	Remove-Policy -Scope User -Path "Software\Policies\Microsoft\Windows\Windows Error Reporting" -Name Disabled
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\PCHealth\ErrorReporting" -Name DoReport

	Get-ScheduledTask -TaskName QueueReporting -ErrorAction Ignore | Enable-ScheduledTask
	Get-Service -Name WerSvc | Set-Service -StartupType Manual -PassThru
	Get-Service -Name WerSvc | Start-Service -PassThru
	Enable-WindowsErrorReporting


	if (-not (Test-Path -Path HKLM:\SOFTWARE\Microsoft\WindowsMitigation))
	{
		New-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsMitigation -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Automatically"
		{
			# Run troubleshooters automatically, then notify me
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsMitigation -Name UserPreference -PropertyType DWord -Value 3 -Force
		}
		"Default"
		{
			# Ask me before running troubleshooters
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsMitigation -Name UserPreference -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	The feedback frequency

	.PARAMETER Never
	Change the feedback frequency to "Never"

	.PARAMETER Automatically
	Change the feedback frequency to "Automatically"

	.EXAMPLE
	FeedbackFrequency -Never

	.EXAMPLE
	FeedbackFrequency -Automatically

	.NOTES
	Current user
#>
function FeedbackFrequency
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Never"
		)]
		[switch]
		$Never,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Automatically"
		)]
		[switch]
		$Automatically
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name DoNotShowFeedbackNotifications -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name DoNotShowFeedbackNotifications
	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Siuf\Rules -Name PeriodInNanoSeconds -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Never"
		{
			if (-not (Test-Path -Path HKCU:\Software\Microsoft\Siuf\Rules))
			{
				New-Item -Path HKCU:\Software\Microsoft\Siuf\Rules -Force
			}
			New-ItemProperty -Path HKCU:\Software\Microsoft\Siuf\Rules -Name NumberOfSIUFInPeriod -PropertyType DWord -Value 0 -Force
		}
		"Automatically"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Siuf\Rules -Name NumberOfSIUFInPeriod -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The diagnostics tracking scheduled tasks

	.PARAMETER Disable
	Turn off the diagnostics tracking scheduled tasks

	.PARAMETER Enable
	Turn on the diagnostics tracking scheduled tasks

	.EXAMPLE
	ScheduledTasks -Disable

	.EXAMPLE
	ScheduledTasks -Enable

	.NOTES
	Machine-wide
#>
function ScheduledTasks
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# The following scheduled tasks will be displayed with their checkboxes checked
	[string[]]$CheckedScheduledTasks = @(
		# Gathers Win32 application data for App Backup scenario
		"MareBackup",

		# Collects program telemetry information if opted-in to the Microsoft Customer Experience Improvement Program
		"Microsoft Compatibility Appraiser",

		# Collects program telemetry information if opted-in to the Microsoft Customer Experience Improvement Program
		"Microsoft Compatibility Appraiser Exp",

		# Scans startup entries and raises notification to the user if there are too many startup entries.
		"StartupAppTask",

		# This task collects and uploads autochk SQM data if opted-in to the Microsoft Customer Experience Improvement Program
		"Proxy",

		# If the user has consented to participate in the Windows Customer Experience Improvement Program, this job collects and sends usage data to Microsoft
		"Consolidator",

		# The USB CEIP (Customer Experience Improvement Program) task collects Universal Serial Bus related statistics and information about your machine and sends it to the Windows Device Connectivity engineering group at Microsoft
		# The information received is used to help improve the reliability, stability, and overall functionality of USB in Windows
		# If the user has not consented to participate in Windows CEIP, this task does not do anything
		"UsbCeip",

		# The Windows Disk Diagnostic reports general disk and system information to Microsoft for users participating in the Customer Experience Program
		"Microsoft-Windows-DiskDiagnosticDataCollector",

		# This task shows various Map related toasts
		"MapsToastTask",

		# This task checks for updates to maps which you have downloaded for offline use
		# Disabling this task will prevent Windows from notifying you of updated maps
		"MapsUpdateTask"
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Windows ships the MapsUpdateTask task disabled, so it is not offered to be enabled
			$ScheduledTasks = @(Get-ScheduledTask -TaskName $CheckedScheduledTasks -ErrorAction Ignore | Where-Object -FilterScript {($_.State -eq "Disabled") -and ($_.TaskName -ne "MapsUpdateTask")} | Sort-Object -Property TaskName)
			$ButtonText = $Localization.Enable
		}
		"Disable"
		{
			$ScheduledTasks = @(Get-ScheduledTask -TaskName $CheckedScheduledTasks -ErrorAction Ignore | Where-Object -FilterScript {$_.State -ne "Disabled"} | Sort-Object -Property TaskName)
			$ButtonText = $Localization.Disable
		}
	}

	if ($ScheduledTasks.Count -eq 0)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.NoScheduledTasksFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.NoScheduledTasksFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	Add-Type -AssemblyName PresentationCore, PresentationFramework

[xml]$XAML = @'
<Window
	xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
	xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
	Width="430" Height="500" MinWidth="430" MinHeight="500"
	WindowStartupLocation="CenterScreen" Topmost="True"
	FontFamily="Segoe UI" FontSize="14" Background="#F3F3F3">
	<Window.Resources>
		<Style TargetType="CheckBox">
			<Setter Property="VerticalContentAlignment" Value="Center"/>
		</Style>
	</Window.Resources>
	<Grid>
		<Grid.RowDefinitions>
			<RowDefinition Height="*"/>
			<RowDefinition Height="Auto"/>
		</Grid.RowDefinitions>
		<ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto">
			<StackPanel Name="PanelTasks" Margin="16,8"/>
		</ScrollViewer>
		<Border Grid.Row="1" Background="#FFFFFF" BorderBrush="#E0E0E0" BorderThickness="0,1,0,0" Padding="16,12">
			<Button Name="ButtonApply" HorizontalAlignment="Right" Padding="24,6" IsEnabled="False"/>
		</Border>
	</Grid>
</Window>
'@

	$Form = [System.Windows.Markup.XamlReader]::Load((New-Object -TypeName System.Xml.XmlNodeReader -ArgumentList $XAML))

	$PanelTasks  = $Form.FindName("PanelTasks")
	$ButtonApply = $Form.FindName("ButtonApply")

	$Form.Title          = $Localization.ScheduledTasks
	$ButtonApply.Content = $ButtonText

	# Enable the button only if at least one task is checked
	$UpdateState = {
		$ButtonApply.IsEnabled = [bool]($PanelTasks.Children | Where-Object -FilterScript {$_.IsChecked})
	}

	foreach ($ScheduledTask in $ScheduledTasks)
	{
		$TextBlockTaskName      = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockTaskName.Text = $ScheduledTask.TaskName

		$TextBlockTaskPath      = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockTaskPath.Text = $ScheduledTask.TaskPath.Trim("\")
		$TextBlockTaskPath.FontSize = 12
		$TextBlockTaskPath.Foreground = "#808080"

		$StackPanel = New-Object -TypeName System.Windows.Controls.StackPanel
		$StackPanel.Margin = "6,0,0,0"
		$StackPanel.Children.Add($TextBlockTaskName) | Out-Null
		$StackPanel.Children.Add($TextBlockTaskPath) | Out-Null

		$CheckBox           = New-Object -TypeName System.Windows.Controls.CheckBox
		$CheckBox.Margin    = "0,4"
		$CheckBox.Content   = $StackPanel
		$CheckBox.IsChecked = $true
		$CheckBox.Tag       = $ScheduledTask
		$CheckBox.Add_Click($UpdateState)

		$PanelTasks.Children.Add($CheckBox) | Out-Null
	}

	& $UpdateState

	$ButtonApply.Add_Click({$Form.DialogResult = $true})

	$Form.ShowDialog() | Out-Null

	# Emulate sending the Backspace key to prevent the console window from freezing
	Send-ConsoleBackspace

	if (-not $Form.DialogResult)
	{
		return
	}

	$SelectedTasks = $PanelTasks.Children | Where-Object -FilterScript {$_.IsChecked}

	foreach ($CheckBox in $SelectedTasks)
	{
		$Parameters = @{
			InputObject = $CheckBox.Tag
		}

		switch ($PSCmdlet.ParameterSetName)
		{
			"Enable"
			{
				Enable-ScheduledTask @Parameters
			}
			"Disable"
			{
				Disable-ScheduledTask @Parameters
			}
		}
	}
}

<#
	.SYNOPSIS
	The sign-in info to automatically finish setting up device after an update

	.PARAMETER Disable
	Do not use sign-in info to automatically finish setting up device after an update

	.PARAMETER Enable
	Use sign-in info to automatically finish setting up device after an update

	.EXAMPLE
	SigninInfo -Disable

	.EXAMPLE
	SigninInfo -Enable

	.NOTES
	Current user
#>
function SigninInfo
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name DisableAutomaticRestartSignOn -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name DisableAutomaticRestartSignOn

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			$SID = (Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_UserAccount | Where-Object -FilterScript {$_.Name -eq $env:USERNAME}).SID
			if (-not (Test-Path -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\UserARSO\$SID"))
			{
				New-Item -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\UserARSO\$SID" -Force
			}
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\UserARSO\$SID" -Name OptOut -PropertyType DWord -Value 1 -Force
		}
		"Enable"
		{
			$SID = (Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_UserAccount | Where-Object -FilterScript {$_.Name -eq $env:USERNAME}).SID
			Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon\UserARSO\$SID" -Name OptOut -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Websites' access to my language list to show locally relevant content

	.PARAMETER Disable
	Do not let websites show me locally relevant content by accessing my language list

	.PARAMETER Enable
	Let websites show me locally relevant content by accessing my language list

	.EXAMPLE
	LanguageListAccess -Disable

	.EXAMPLE
	LanguageListAccess -Enable

	.NOTES
	Current user
#>
function LanguageListAccess
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\International\User Profile" -Name HttpAcceptLanguageOptOut -PropertyType DWord -Value 1 -Force
		}
		"Enable"
		{
			Remove-ItemProperty -Path "HKCU:\Control Panel\International\User Profile" -Name HttpAcceptLanguageOptOut -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The permission for apps to show me personalized ads by using my advertising ID and for Microsoft to use my diagnostic data for personalized tips, ads, and recommendations

	.PARAMETER Disable
	Do not let apps show me personalized ads by using my advertising ID and do not let Microsoft use my diagnostic data for personalized tips, ads, and recommendations

	.PARAMETER Enable
	Let apps show me personalized ads by using my advertising ID and let Microsoft use my diagnostic data for personalized tips, ads, and recommendations

	.EXAMPLE
	AdvertisingID -Disable

	.EXAMPLE
	AdvertisingID -Enable

	.NOTES
	Current user
#>
function AdvertisingID
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo -Name DisabledByGroupPolicy -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\AdvertisingInfo -Name DisabledByGroupPolicy
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\CloudContent -Name DisableTailoredExperiencesWithDiagnosticData -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\CloudContent -Name DisableTailoredExperiencesWithDiagnosticData

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo -Name Enabled -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy -Name TailoredExperiencesWithDiagnosticDataEnabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo -Name Enabled -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy -Name TailoredExperiencesWithDiagnosticDataEnabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	The Windows welcome experience after updates and when signed in to show what's new and suggested

	.PARAMETER Hide
	Hide the Windows welcome experience after updates and when signed in to show what's new and suggested

	.PARAMETER Show
	Show the Windows welcome experience after updates and when signed in to show what's new and suggested

	.EXAMPLE
	WindowsWelcomeExperience -Hide

	.EXAMPLE
	WindowsWelcomeExperience -Show

	.NOTES
	Current user
#>
function WindowsWelcomeExperience
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-310093Enabled -PropertyType DWord -Value 1 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-310093Enabled -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Getting tips and suggestions when I use Windows

	.PARAMETER Enable
	Get tips and suggestions when I use Windows

	.PARAMETER Disable
	Do not get tips and suggestions when I use Windows

	.EXAMPLE
	WindowsTips -Disable

	.EXAMPLE
	WindowsTips -Enable

	.NOTES
	Current user
#>
function WindowsTips
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent -Name DisableSoftLanding -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\CloudContent -Name DisableSoftLanding

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-338389Enabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-338389Enabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Show me suggested content in the Settings app

	.PARAMETER Hide
	Do not show me suggested content in the Settings app

	.PARAMETER Show
	Show me suggested content in the Settings app

	.EXAMPLE
	SettingsSuggestedContent -Hide

	.EXAMPLE
	SettingsSuggestedContent -Show

	.NOTES
	Current user
#>
function SettingsSuggestedContent
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-338393Enabled -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-353694Enabled -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-353696Enabled -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-338393Enabled -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-353694Enabled -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SubscribedContent-353696Enabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Automatic installation of suggested apps

	.PARAMETER Disable
	Turn off automatic installation of suggested apps

	.PARAMETER Enable
	Turn on automatic installation of suggested apps

	.EXAMPLE
	AppsSilentInstalling -Disable

	.EXAMPLE
	AppsSilentInstalling -Enable

	.NOTES
	Current user
#>
function AppsSilentInstalling
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent -Name DisableWindowsConsumerFeatures -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\CloudContent -Name DisableWindowsConsumerFeatures

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SilentInstalledAppsEnabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager -Name SilentInstalledAppsEnabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Ways to get the most out of Windows and finish setting up this device

	.PARAMETER Disable
	Do not suggest ways to get the most out of Windows and finish setting up this device

	.PARAMETER Enable
	Suggest ways to get the most out of Windows and finish setting up this device

	.EXAMPLE
	WhatsNewInWindows -Disable

	.EXAMPLE
	WhatsNewInWindows -Enable

	.NOTES
	Current user
#>
function WhatsNewInWindows
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement -Name ScoobeSystemSettingEnabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement -Name ScoobeSystemSettingEnabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Bing search in the Start menu and search highlights

	.PARAMETER Disable
	Disable Bing search in the Start menu and hide search highlights

	.PARAMETER Enable
	Enable Bing search in the Start menu and show search highlights

	.EXAMPLE
	BingSearch -Disable

	.EXAMPLE
	BingSearch -Enable

	.NOTES
	Current user
#>
function BingSearch
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name EnableDynamicContentInWSB -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name EnableDynamicContentInWSB

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			if (-not (Test-Path -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer))
			{
				New-Item -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Force
			}
			New-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name DisableSearchBoxSuggestions -PropertyType DWord -Value 1 -Force
			Add-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableSearchBoxSuggestions -Type DWORD -Value 1

			# Search highlights come from the web search and are hidden together with it
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings -Name IsDynamicSearchBoxEnabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Search -Name BingSearchEnabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name DisableSearchBoxSuggestions -Force -ErrorAction Ignore
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableSearchBoxSuggestions

			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SearchSettings -Name IsDynamicSearchBoxEnabled -PropertyType DWord -Value 1 -Force
		}
	}
}
#endregion Privacy & Telemetry

#region UI & Personalization

<#
	.SYNOPSIS
	The "This PC" icon on the desktop

	.PARAMETER Show
	Show the "This PC" icon on the desktop

	.PARAMETER Hide
	Hide the "This PC" icon on the desktop

	.EXAMPLE
	ThisPC -Show

	.EXAMPLE
	ThisPC -Hide

	.NOTES
	Current user
#>
function ThisPC
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel))
			{
				New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel -Force
			}
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel -Name "{20D04FE0-3AEA-1069-A2D8-08002B30309D}" -PropertyType DWord -Value 0 -Force
		}
		"Hide"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\HideDesktopIcons\NewStartPanel -Name "{20D04FE0-3AEA-1069-A2D8-08002B30309D}" -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Item check boxes

	.PARAMETER Disable
	Do not use item check boxes

	.PARAMETER Enable
	Use item check boxes

	.EXAMPLE
	CheckBoxes -Disable

	.EXAMPLE
	CheckBoxes -Enable

	.NOTES
	Current user
#>
function CheckBoxes
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name AutoCheckSelect -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name AutoCheckSelect -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Hidden files, folders, and drives

	.PARAMETER Enable
	Show hidden files, folders, and drives

	.PARAMETER Disable
	Do not show hidden files, folders, and drives

	.EXAMPLE
	HiddenItems -Enable

	.EXAMPLE
	HiddenItems -Disable

	.NOTES
	Current user
#>
function HiddenItems
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Hidden -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Hidden -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	File name extensions

	.PARAMETER Show
	Show file name extensions

	.PARAMETER Hide
	Hide file name extensions

	.EXAMPLE
	FileExtensions -Show

	.EXAMPLE
	FileExtensions -Hide

	.NOTES
	Current user
#>
function FileExtensions
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name HideFileExt -PropertyType DWord -Value 0 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name HideFileExt -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Folder merge conflicts

	.PARAMETER Show
	Show folder merge conflicts

	.PARAMETER Hide
	Hide folder merge conflicts

	.EXAMPLE
	MergeConflicts -Show

	.EXAMPLE
	MergeConflicts -Hide

	.NOTES
	Current user
#>
function MergeConflicts
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name HideMergeConflicts -PropertyType DWord -Value 0 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name HideMergeConflicts -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Configure how to open File Explorer

	.PARAMETER ThisPC
	Open File Explorer to "This PC"

	.PARAMETER QuickAccess
	Open File Explorer to "Home"

	.EXAMPLE
	OpenFileExplorerTo -ThisPC

	.EXAMPLE
	OpenFileExplorerTo -QuickAccess

	.NOTES
	Current user
#>
function OpenFileExplorerTo
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "ThisPC"
		)]
		[switch]
		$ThisPC,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "QuickAccess"
		)]
		[switch]
		$QuickAccess
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"ThisPC"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name LaunchTo -PropertyType DWord -Value 1 -Force
		}
		"QuickAccess"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name LaunchTo -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	File Explorer mode

	.PARAMETER Disable
	Disable File Explorer compact mode

	.PARAMETER Enable
	Enable File Explorer compact mode

	.EXAMPLE
	FileExplorerCompactMode -Disable

	.EXAMPLE
	FileExplorerCompactMode -Enable

	.NOTES
	Current user
#>
function FileExplorerCompactMode
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name UseCompactMode -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name UseCompactMode -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Sync provider notifications in File Explorer

	.PARAMETER Hide
	Hide sync provider notifications in File Explorer

	.PARAMETER Show
	Show sync provider notifications in File Explorer

	.EXAMPLE
	OneDriveFileExplorerAd -Hide

	.EXAMPLE
	OneDriveFileExplorerAd -Show

	.NOTES
	Current user
#>
function OneDriveFileExplorerAd
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowSyncProviderNotifications -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowSyncProviderNotifications -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	The file transfer dialog box mode

	.PARAMETER Detailed
	Show the file transfer dialog box in the detailed mode

	.PARAMETER Compact
	Show the file transfer dialog box in the compact mode

	.EXAMPLE
	FileTransferDialog -Detailed

	.EXAMPLE
	FileTransferDialog -Compact

	.NOTES
	Current user
#>
function FileTransferDialog
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Detailed"
		)]
		[switch]
		$Detailed,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Compact"
		)]
		[switch]
		$Compact
	)

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Detailed"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager -Name EnthusiastMode -PropertyType DWord -Value 1 -Force
		}
		"Compact"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\OperationStatusManager -Name EnthusiastMode -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	The Recycle Bin delete confirmation dialog

	.PARAMETER Enable
	Display the Recycle Bin delete confirmation dialog

	.PARAMETER Disable
	Do not display the Recycle Bin delete confirmation dialog

	.EXAMPLE
	RecycleBinDeleteConfirmation -Enable

	.EXAMPLE
	RecycleBinDeleteConfirmation -Disable

	.NOTES
	Current user
#>
function RecycleBinDeleteConfirmation
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name ConfirmFileDelete -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name ConfirmFileDelete
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name ConfirmFileDelete

	$ShellState = Get-ItemPropertyValue -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShellState

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			$ShellState[4] = $ShellState[4] -band -bnot 0x00000004
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShellState -PropertyType Binary -Value $ShellState -Force
		}
		"Disable"
		{
			$ShellState[4] = $ShellState[4] -bor 0x00000004
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShellState -PropertyType Binary -Value $ShellState -Force
		}
	}
}

<#
	.SYNOPSIS
	Recently used files in File Explorer Home

	.PARAMETER Hide
	Hide recently used files in File Explorer Home

	.PARAMETER Show
	Show recently used files in File Explorer Home

	.EXAMPLE
	QuickAccessRecentFiles -Hide

	.EXAMPLE
	QuickAccessRecentFiles -Show

	.NOTES
	Current user
#>
function QuickAccessRecentFiles
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShowRecent -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShowRecent -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Frequently used folders in Quick access

	.PARAMETER Hide
	Hide frequently used folders in Quick access

	.PARAMETER Show
	Show frequently used folders in Quick access

	.EXAMPLE
	QuickAccessFrequentFolders -Hide

	.EXAMPLE
	QuickAccessFrequentFolders -Show

	.NOTES
	Current user
#>
function QuickAccessFrequentFolders
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShowFrequent -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name ShowFrequent -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Files and folders grouping in the Downloads folder

	.PARAMETER None
	Do not group files and folders in the Downloads folder

	.PARAMETER Default
	Group files and folders by date modified in the Downloads folder

	.EXAMPLE
	FolderGroupBy -None

	.EXAMPLE
	FolderGroupBy -Default

	.NOTES
	Current user
#>
function FolderGroupBy
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "None"
		)]
		[switch]
		$None,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"None"
		{
			# Clear any Common Dialog views
			Remove-Item -Path "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\Bags\*\Shell\{885A186E-A440-4ADA-812B-DB871B942259}" -Recurse -Force -ErrorAction Ignore

			# https://learn.microsoft.com/en-us/windows/win32/properties/props-system-null
			if (-not (Test-Path -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}"))
			{
				New-Item -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Force
			}
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name ColumnList -PropertyType String -Value "System.Null" -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name GroupBy -PropertyType String -Value "System.Null" -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name LogicalViewMode -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name Name -PropertyType String -Value NoName -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name Order -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name PrimaryProperty -PropertyType String -Value "System.ItemNameDisplay" -Force
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}\TopViews\{00000000-0000-0000-0000-000000000000}" -Name SortByList -PropertyType String -Value "prop:System.ItemNameDisplay" -Force
		}
		"Default"
		{
			Remove-Item -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FolderTypes\{885a186e-a440-4ada-812b-db871b942259}" -Recurse -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Expand to current folder in navigation pane

	.PARAMETER Disable
	Do not expand to open folder on navigation pane

	.PARAMETER Enable
	Expand to open folder on navigation pane

	.EXAMPLE
	NavigationPaneExpand -Disable

	.EXAMPLE
	NavigationPaneExpand -Enable

	.NOTES
	Current user
#>
function NavigationPaneExpand
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name NavPaneExpandToCurrentFolder -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name NavPaneExpandToCurrentFolder -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Taskbar position

	.PARAMETER Bottom
	Set taskbar position to the bottom

	.PARAMETER Top
	Set taskbar position to the top

	.PARAMETER Left
	Set taskbar position to the left

	.PARAMETER Right
	Set taskbar position to the right

	.EXAMPLE
	TaskbarPosition -Bottom

	.EXAMPLE
	TaskbarPosition -Top

	.EXAMPLE
	TaskbarPosition -Left

	.EXAMPLE
	TaskbarPosition -Right

	.NOTES
	Current user
#>
function TaskbarPosition
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Bottom"
		)]
		[switch]
		$Bottom,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Top"
		)]
		[switch]
		$Top,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Left"
		)]
		[switch]
		$Left,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Right"
		)]
		[switch]
		$Right
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\Software\Policies\Microsoft\Windows\Explorer -Name DisableTaskbarPosition -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableTaskbarPosition
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableTaskbarPosition

	switch ($PSCmdlet.ParameterSetName)
	{
		"Bottom"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name TaskbarLocation -PropertyType DWord -Value 3 -Force
		}
		"Top"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name TaskbarLocation -PropertyType DWord -Value 1 -Force
		}
		"Left"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name TaskbarLocation -PropertyType DWord -Value 0 -Force
		}
		"Right"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced" -Name TaskbarLocation -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	Taskbar alignment

	.PARAMETER Left
	Set taskbar alignment to the left

	.PARAMETER Center
	Set taskbar alignment to the center

	.EXAMPLE
	TaskbarAlignment -Center

	.EXAMPLE
	TaskbarAlignment -Left

	.NOTES
	Current user
#>
function TaskbarAlignment
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Left"
		)]
		[switch]
		$Left,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Center"
		)]
		[switch]
		$Center
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Center"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarAl -PropertyType DWord -Value 1 -Force
		}
		"Left"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarAl -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	The Widgets icon on the taskbar

	.PARAMETER Hide
	Hide the Widgets icon on the taskbar

	.PARAMETER Show
	Show the Widgets icon on the taskbar

	.EXAMPLE
	TaskbarWidgets -Hide

	.EXAMPLE
	TaskbarWidgets -Show

	.NOTES
	Current user
#>
function TaskbarWidgets
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	if (-not (Get-AppxPackage -Name MicrosoftWindows.Client.WebExperience))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.WidgetNotInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.WidgetNotInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\PolicyManager\default\NewsAndInterests\AllowNewsAndInterests -Name value -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Dsh -Name AllowNewsAndInterests -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Dsh -Name AllowNewsAndInterests

	# We cannot set a value to TaskbarDa via any API, except by copying powershell.exe (or any other tricks) under a different name, because the UCPD driver tracks all executables to block access to the registry
	Copy-Item -Path "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Destination "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -Force

	$Global:LASTEXITCODE = 0

	try
	{
		switch ($PSCmdlet.ParameterSetName)
		{
			"Hide"
			{
				& "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -NoProfile -Command {New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarDa -PropertyType DWord -Value 0 -Force}
			}
			"Show"
			{
				& "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -NoProfile -Command {New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarDa -PropertyType DWord -Value 1 -Force}
			}
		}
	}
	finally
	{
		Remove-Item -Path "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -Force -ErrorAction Ignore
	}

	# The value was not written, for example because the UCPD driver blocks the copy as well. The copy shows the error itself, but that error does not get to the list of errors of the script
	if ($LASTEXITCODE -ne 0)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -Verbose
		Write-Error -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -ErrorAction SilentlyContinue
	}
}

<#
	.SYNOPSIS
	Search on the taskbar

	.PARAMETER Hide
	Hide the search on the taskbar

	.PARAMETER SearchIcon
	Show the search icon on the taskbar

	.PARAMETER SearchIconLabel
	Show the search icon and label on the taskbar

	.PARAMETER SearchBox
	Show the search box on the taskbar

	.EXAMPLE
	TaskbarSearch -Hide

	.EXAMPLE
	TaskbarSearch -SearchIcon

	.EXAMPLE
	TaskbarSearch -SearchIconLabel

	.EXAMPLE
	TaskbarSearch -SearchBox

	.NOTES
	Current user
#>
function TaskbarSearch
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "SearchIcon"
		)]
		[switch]
		$SearchIcon,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "SearchIconLabel"
		)]
		[switch]
		$SearchIconLabel,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "SearchBox"
		)]
		[switch]
		$SearchBox
	)

	# Remove all policies in order to make changes visible in UI
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\PolicyManager\default\Search\DisableSearch -Name value -PropertyType DWord -Value 0 -Force
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name DisableSearch, SearchOnTaskbarMode -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name DisableSearch
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name SearchOnTaskbarMode

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Search -Name SearchboxTaskbarMode -PropertyType DWord -Value 0 -Force
		}
		"SearchIcon"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Search -Name SearchboxTaskbarMode -PropertyType DWord -Value 1 -Force
		}
		"SearchIconLabel"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Search -Name SearchboxTaskbarMode -PropertyType DWord -Value 3 -Force
		}
		"SearchBox"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Search -Name SearchboxTaskbarMode -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	Task view button on the taskbar

	.PARAMETER Hide
	Hide the Task view button on the taskbar

	.PARAMETER Show
	Show the Task view button on the taskbar

	.EXAMPLE
	TaskViewButton -Hide

	.EXAMPLE
	TaskViewButton -Show

	.NOTES
	Current user
#>
function TaskViewButton
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideTaskViewButton -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name HideTaskViewButton
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideTaskViewButton

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowTaskViewButton -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowTaskViewButton -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Seconds in system tray clock

	.PARAMETER Show
	Show seconds in system tray clock

	.PARAMETER Hide
	Hide seconds in system tray clock

	.EXAMPLE
	SecondsInSystemClock -Show

	.EXAMPLE
	SecondsInSystemClock -Hide

	.NOTES
	Current user
#>
function SecondsInSystemClock
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowSecondsInSystemClock -PropertyType DWord -Value 1 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowSecondsInSystemClock -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Time in Notification Center

	.PARAMETER Show
	Show time in Notification Center

	.PARAMETER Hide
	Hide time in Notification Center

	.EXAMPLE
	ClockInNotificationCenter -Show

	.EXAMPLE
	ClockInNotificationCenter -Hide

	.NOTES
	Current user
#>
function ClockInNotificationCenter
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowClockInNotificationCenter -PropertyType DWord -Value 1 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name ShowClockInNotificationCenter -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Combine taskbar buttons and hide labels

	.PARAMETER Always
	Combine taskbar buttons and always hide labels

	.PARAMETER Full
	Combine taskbar buttons and hide labels when taskbar is full

	.PARAMETER Never
	Combine taskbar buttons and never hide labels

	.EXAMPLE
	TaskbarCombine -Always

	.EXAMPLE
	TaskbarCombine -Full

	.EXAMPLE
	TaskbarCombine -Never

	.NOTES
	Current user
#>
function TaskbarCombine
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Always"
		)]
		[switch]
		$Always,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Full"
		)]
		[switch]
		$Full,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Never"
		)]
		[switch]
		$Never
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoTaskGrouping -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoTaskGrouping
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoTaskGrouping

	switch ($PSCmdlet.ParameterSetName)
	{
		"Always"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarGlomLevel -PropertyType DWord -Value 0 -Force
		}
		"Full"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarGlomLevel -PropertyType DWord -Value 1 -Force
		}
		"Never"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name TaskbarGlomLevel -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	Unpin shortcuts from the taskbar

	.PARAMETER Shortcuts
	Shortcuts to unpin from the taskbar: Edge (Microsoft Edge), Store (Microsoft Store), Outlook

	.EXAMPLE
	UnpinTaskbarShortcuts -Shortcuts Edge, Store, Outlook

	.NOTES
	Current user
#>
function UnpinTaskbarShortcuts
{
	[CmdletBinding()]
	param
	(
		[Parameter(Mandatory = $true)]
		[ValidateSet("Edge", "Store", "Outlook")]
		[string[]]
		$Shortcuts
	)

	# Extract localized "Unpin from taskbar" string from %SystemRoot%\System32\shell32.dll
	$LocalizedString = [WinAPI.GetStrings]::GetString(5387)

	$Shell = New-Object -ComObject Shell.Application

	# Get all apps once
	$Apps = @($Shell.NameSpace("shell:::{4234d49b-0245-4df3-b780-3893943456e1}").Items())

	foreach ($Shortcut in $Shortcuts)
	{
		switch ($Shortcut)
		{
			Edge
			{
				if (Test-Path -Path "$env:AppData\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar\Microsoft Edge.lnk")
				{
					$ShortcutItem = $Shell.NameSpace("$env:AppData\Microsoft\Internet Explorer\Quick Launch\User Pinned\TaskBar").ParseName("Microsoft Edge.lnk")
					$ShortcutItem.Verbs() | Where-Object -FilterScript {$_.Name -eq $LocalizedString} | ForEach-Object -Process {$_.DoIt()}
				}
			}
			Store
			{
				$Apps | Where-Object -FilterScript {$_.Name -eq "Microsoft Store"} | ForEach-Object -Process {
					$_.Verbs() | Where-Object -FilterScript {$_.Name -eq $LocalizedString} | ForEach-Object -Process {$_.DoIt()}
				}
			}
			Outlook
			{
				$Apps | Where-Object -FilterScript {$_.Name -match "Outlook"} | ForEach-Object -Process {
					$_.Verbs() | Where-Object -FilterScript {$_.Name -eq $LocalizedString} | ForEach-Object -Process {$_.DoIt()}
				}
			}
		}
	}
}

<#
	.SYNOPSIS
	"End task" in the taskbar by right-click

	.PARAMETER Enable
	Enable "End task" in the taskbar by right-click

	.PARAMETER Disable
	Disable "End task" in the taskbar by right-click

	.EXAMPLE
	TaskbarEndTask -Enable

	.EXAMPLE
	TaskbarEndTask -Disable

	.NOTES
	Current user
#>
function TaskbarEndTask
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings -Name TaskbarEndTask -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced\TaskbarDeveloperSettings -Name TaskbarEndTask -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The Control Panel icons view

	.PARAMETER Category
	View the Control Panel icons by category

	.PARAMETER LargeIcons
	View the Control Panel icons by large icons

	.PARAMETER SmallIcons
	View the Control Panel icons by small icons

	.EXAMPLE
	ControlPanelView -Category

	.EXAMPLE
	ControlPanelView -LargeIcons

	.EXAMPLE
	ControlPanelView -SmallIcons

	.NOTES
	Current user
#>
function ControlPanelView
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Category"
		)]
		[switch]
		$Category,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "LargeIcons"
		)]
		[switch]
		$LargeIcons,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "SmallIcons"
		)]
		[switch]
		$SmallIcons
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name ForceClassicControlPanel -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name ForceClassicControlPanel

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Category"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name AllItemsIconView -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name StartupPage -PropertyType DWord -Value 0 -Force
		}
		"LargeIcons"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name AllItemsIconView -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name StartupPage -PropertyType DWord -Value 1 -Force
		}
		"SmallIcons"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name AllItemsIconView -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\ControlPanel -Name StartupPage -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	The default Windows mode

	.PARAMETER Dark
	Set the default Windows mode to dark

	.PARAMETER Light
	Set the default Windows mode to light

	.EXAMPLE
	WindowsColorMode -Dark

	.EXAMPLE
	WindowsColorMode -Light

	.NOTES
	Current user
#>
function WindowsColorMode
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Dark"
		)]
		[switch]
		$Dark,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Light"
		)]
		[switch]
		$Light
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Dark"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize -Name SystemUsesLightTheme -PropertyType DWord -Value 0 -Force
		}
		"Light"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize -Name SystemUsesLightTheme -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	The default app mode

	.PARAMETER Dark
	Set the default app mode to dark

	.PARAMETER Light
	Set the default app mode to light

	.EXAMPLE
	AppColorMode -Dark

	.EXAMPLE
	AppColorMode -Light

	.NOTES
	Current user
#>
function AppColorMode
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Dark"
		)]
		[switch]
		$Dark,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Light"
		)]
		[switch]
		$Light
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Dark"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize -Name AppsUseLightTheme -PropertyType DWord -Value 0 -Force
		}
		"Light"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize -Name AppsUseLightTheme -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	First sign-in animation after the upgrade

	.PARAMETER Disable
	Disable first sign-in animation after the upgrade

	.PARAMETER Enable
	Enable first sign-in animation after the upgrade

	.EXAMPLE
	FirstLogonAnimation -Disable

	.EXAMPLE
	FirstLogonAnimation -Enable

	.NOTES
	Machine-wide
#>
function FirstLogonAnimation
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableFirstLogonAnimation -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableFirstLogonAnimation

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name EnableFirstLogonAnimation -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name EnableFirstLogonAnimation -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	The quality factor of the JPEG desktop wallpapers

	.PARAMETER Max
	Set the quality factor of the JPEG desktop wallpapers to maximum

	.PARAMETER Default
	Set the quality factor of the JPEG desktop wallpapers to default

	.EXAMPLE
	JPEGWallpapersQuality -Max

	.EXAMPLE
	JPEGWallpapersQuality -Default

	.NOTES
	Current user
#>
function JPEGWallpapersQuality
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Max"
		)]
		[switch]
		$Max,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Max"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name JPEGImportQuality -PropertyType DWord -Value 100 -Force
		}
		"Default"
		{
			Remove-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name JPEGImportQuality -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Adding the "- Shortcut" suffix to the names of created shortcuts

	.PARAMETER Disable
	Do not add the "- Shortcut" suffix to the file name of created shortcuts

	.PARAMETER Enable
	Add the "- Shortcut" suffix to the file name of created shortcuts

	.EXAMPLE
	ShortcutsSuffix -Disable

	.EXAMPLE
	ShortcutsSuffix -Enable

	.NOTES
	Current user
#>
function ShortcutsSuffix
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer -Name link -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates))
			{
				New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates -Force
			}
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates -Name ShortcutNameTemplate -PropertyType String -Value "%s.lnk" -Force
		}
		"Enable"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\NamingTemplates -Name ShortcutNameTemplate -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Windows snapping

	.PARAMETER Disable
	When I snap a window, do not show what I can snap next to it

	.PARAMETER Enable
	When I snap a window, show what I can snap next to it

	.EXAMPLE
	SnapAssist -Disable

	.EXAMPLE
	SnapAssist -Enable

	.NOTES
	Current user
#>
function SnapAssist
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Property type is string
	New-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name WindowArrangementActive -PropertyType String -Value 1 -Force

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name SnapAssist -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name SnapAssist -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Title bar window shake

	.PARAMETER Enable
	When I grab a window's title bar and shake it, minimize all other windows

	.PARAMETER Disable
	When I grab a window's title bar and shake it, don't minimize all other windows

	.EXAMPLE
	AeroShaking -Enable

	.EXAMPLE
	AeroShaking -Disable

	.NOTES
	Current user
#>
function AeroShaking
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name NoWindowMinimizingShortcuts -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name NoWindowMinimizingShortcuts
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name NoWindowMinimizingShortcuts

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name DisallowShaking -PropertyType DWord -Value 0 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name DisallowShaking -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Free "Windows 11 Cursors Concept" cursors from Jepri Creations

	.PARAMETER Dark
	Download and install free dark "Windows 11 Cursors Concept" cursors from Jepri Creations

	.PARAMETER Light
	Download and install free light "Windows 11 Cursors Concept" cursors from Jepri Creations

	.PARAMETER Default
	Set default cursors

	.EXAMPLE
	Install-Cursors -Dark

	.EXAMPLE
	Install-Cursors -Light

	.EXAMPLE
	Install-Cursors -Default

	.LINK
	https://www.deviantart.com/jepricreations/art/Windows-11-Cursors-Concept-886489356

	.NOTES
	The 14/12/24 version

	.NOTES
	Current user
#>
function Install-Cursors
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Dark"
		)]
		[switch]
		$Dark,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Light"
		)]
		[switch]
		$Light,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	if (-not $Default)
	{
		try
		{
			# Download cursors
			# tar.exe cannot extract an archive if it is located in a folder whose path includes $env:USERPROFILE path, so we download the archive to the $env:SystemRoot\Cursors folder
			# The archive was downloaded to "Cursors" folder using GitHub CI/CD workflow from https://jepricreations.com/products/w11-cursor-concept-free
			# https://github.com/farag2/Sophia-Script-for-Windows/tree/main/Cursors
			# https://github.com/farag2/Sophia-Script-for-Windows/blob/main/.github/workflows/Cursors.yml
			$Parameters = @{
				Uri                      = "https://raw.githubusercontent.com/farag2/Sophia-Script-for-Windows/refs/heads/main/Cursors/w11-cursor-concept-free.zip"
				OutFile                  = "$env:SystemRoot\Cursors\w11-cursor-concept-free.zip"
				UseBasicParsing          = $true
				ConnectionTimeoutSeconds = 5
				OperationTimeoutSeconds  = 90
				Verbose                  = $true
			}
			Invoke-WebRequest @Parameters
		}
		catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
		{
			# A part of the file that was downloaded before the connection broke is not left behind
			if ($Parameters.OutFile)
			{
				Remove-Item -Path $Parameters.OutFile -Force -ErrorAction Ignore
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
			Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

			return
		}
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		{$_ -in @("Dark", "Light")}
		{
			# "Dark" or "Light"
			$Theme = $PSCmdlet.ParameterSetName
			# "W11 Cursor Dark Free" or "W11 Cursor Light Free"
			$Folder = "W11 Cursor $Theme Free"

			if (-not (Test-Path -Path "$env:SystemRoot\Cursors\$Folder"))
			{
				New-Item -Path "$env:SystemRoot\Cursors\$Folder" -ItemType Directory -Force
			}

			# Extract archive from "dark" or "light" folder only
			& "$env:SystemRoot\System32\tar.exe" -xvf "$env:SystemRoot\Cursors\w11-cursor-concept-free.zip" -C "$env:SystemRoot\Cursors\$Folder" --strip-components=1 "$($Theme.ToLower())/"

			# An archive that was not downloaded to the end is extracted only in part: the cursors are left as they are
			if ($LASTEXITCODE -ne 0)
			{
				Remove-Item -Path "$env:SystemRoot\Cursors\w11-cursor-concept-free.zip" -Force -ErrorAction Ignore

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name "(default)" -PropertyType String -Value "$Folder by Jepri Creations" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name AppStarting -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\appstarting.ani" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Arrow -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\arrow.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Crosshair -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\crosshair.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Hand -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\hand.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Help -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\help.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name IBeam -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\ibeam.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name No -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\no.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name NWPen -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\nwpen.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Person -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\person.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Pin -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\pin.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name "Scheme Source" -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeAll -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\sizeall.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNESW -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\sizenesw.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNS -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\sizens.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNWSE -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\sizenwse.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeWE -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\sizewe.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name UpArrow -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\uparrow.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Wait -PropertyType ExpandString -Value "%SystemRoot%\Cursors\$Folder\wait.ani" -Force

			if (-not (Test-Path -Path "HKCU:\Control Panel\Cursors\Schemes"))
			{
				New-Item -Path "HKCU:\Control Panel\Cursors\Schemes" -Force
			}
			$Schemes = @(
				"%SystemRoot%\Cursors\$Folder\arrow.cur",
				"%SystemRoot%\Cursors\$Folder\help.cur",
				"%SystemRoot%\Cursors\$Folder\appstarting.ani",
				"%SystemRoot%\Cursors\$Folder\wait.ani",
				"%SystemRoot%\Cursors\$Folder\crosshair.cur",
				"%SystemRoot%\Cursors\$Folder\ibeam.cur",
				"%SystemRoot%\Cursors\$Folder\nwpen.cur",
				"%SystemRoot%\Cursors\$Folder\no.cur",
				"%SystemRoot%\Cursors\$Folder\sizens.cur",
				"%SystemRoot%\Cursors\$Folder\sizewe.cur",
				"%SystemRoot%\Cursors\$Folder\sizenwse.cur",
				"%SystemRoot%\Cursors\$Folder\sizenesw.cur",
				"%SystemRoot%\Cursors\$Folder\sizeall.cur",
				"%SystemRoot%\Cursors\$Folder\uparrow.cur",
				"%SystemRoot%\Cursors\$Folder\hand.cur",
				"%SystemRoot%\Cursors\$Folder\person.cur",
				"%SystemRoot%\Cursors\$Folder\pin.cur"
			) -join ","
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors\Schemes" -Name "$Folder by Jepri Creations" -PropertyType String -Value $Schemes -Force

			Start-Sleep -Seconds 1

			Remove-Item -Path "$env:SystemRoot\Cursors\w11-cursor-concept-free.zip", "$env:SystemRoot\Cursors\$Folder\Install.inf" -Force -ErrorAction Ignore
		}
		"Default"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name "(default)" -PropertyType String -Value "" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name AppStarting -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_working.ani" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Arrow -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_arrow.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Crosshair -PropertyType ExpandString -Value "" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Hand -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_link.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Help -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_helpsel.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name IBeam -PropertyType ExpandString -Value "" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name No -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_unavail.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name NWPen -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_pen.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Person -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_person.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Pin -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_pin.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name "Scheme Source" -PropertyType DWord -Value 2 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeAll -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_move.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNESW -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_nesw.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNS -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_ns.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeNWSE -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_nwse.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name SizeWE -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_ew.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name UpArrow -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_up.cur" -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Cursors" -Name Wait -PropertyType ExpandString -Value "%SystemRoot%\cursors\aero_busy.ani" -Force
		}
	}

	# Reload cursors on-the-fly
	[WinAPI.Cursor]::SystemParametersInfo(0x0057, 0, [IntPtr]::Zero, 0)
}

<#
	.SYNOPSIS
	Mouse acceleration ("Enhance pointer precision")

	.PARAMETER Disable
	Turn off mouse acceleration: the pointer moves the same distance however fast the mouse is moved

	.PARAMETER Enable
	Turn on mouse acceleration (default value)

	.EXAMPLE
	MouseAcceleration -Disable

	.EXAMPLE
	MouseAcceleration -Enable

	.NOTES
	Current user
#>
function MouseAcceleration
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseSpeed -PropertyType String -Value 0 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseThreshold1 -PropertyType String -Value 0 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseThreshold2 -PropertyType String -Value 0 -Force

			# Apply the new values at once, without signing out
			[void][WinAPI.Mouse]::SetAcceleration($false)
		}
		"Enable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseSpeed -PropertyType String -Value 1 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseThreshold1 -PropertyType String -Value 6 -Force
			New-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name MouseThreshold2 -PropertyType String -Value 10 -Force

			# Apply the new values at once, without signing out
			[void][WinAPI.Mouse]::SetAcceleration($true)
		}
	}
}

<#
	.SYNOPSIS
	Recently added apps on Start

	.PARAMETER Hide
	Hide recently added apps on Start

	.PARAMETER Show
	Show recently added apps on Start

	.EXAMPLE
	RecentlyAddedStartApps -Hide

	.EXAMPLE
	RecentlyAddedStartApps -Show

	.NOTES
	Current user
#>
function RecentlyAddedStartApps
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowRecentList -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowRecentList -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Unpin all apps from Start

	.EXAMPLE
	UnpinAllStartTiles

	.NOTES
	Current user
#>
function UnpinAllStartTiles
{
	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMorePrograms -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMorePrograms
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMorePrograms

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# https://learn.microsoft.com/en-us/windows/configuration/start/layout
	# Save in UTF8 without BOM
	Set-Content -Path "$env:TEMP\Nopins.json" -Value '{"pinnedList":[]}' -Encoding utf8NoBOM -NoNewline -Force

	if (-not (Test-Path -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer))
	{
		New-Item -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Force
	}
	New-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name ConfigureStartPins -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name ConfigureStartPinsJSON -PropertyType ExpandString -Value "$env:TEMP\Nopins.json" -Force

	Start-Sleep -Seconds 3
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name ConfigureStartPins, ConfigureStartPinsJSON -Force -ErrorAction Ignore
	Get-Item -Path "$env:TEMP\Nopins.json" -Force -ErrorAction Ignore | Remove-Item -Force -ErrorAction Ignore
}

<#
	.SYNOPSIS
	Set the "All apps" view in Start

	.PARAMETER Category
	Use Category View for All Apps on Start

	.PARAMETER Grid
	Use Grid View for All Apps on Start

	.PARAMETER List
	Use List View for All Apps on Start

	.EXAMPLE
	StartAppsView -Category

	.EXAMPLE
	StartAppsView -Grid

	.EXAMPLE
	StartAppsView -List

	.NOTES
	Current user
#>
function StartAppsView
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Category"
		)]
		[switch]
		$Category,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Grid"
		)]
		[switch]
		$Grid,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "List"
		)]
		[switch]
		$List
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideCategoryView -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name HideCategoryView
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideCategoryView

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Category"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name AllAppsViewMode -PropertyType DWord -Value 0 -Force
		}
		"Grid"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name AllAppsViewMode -PropertyType DWord -Value 1 -Force
		}
		"List"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name AllAppsViewMode -PropertyType DWord -Value 2 -Force
		}
	}
}

<#
	.SYNOPSIS
	Most used apps on Start

	.PARAMETER Hide
	Hide most used apps on Start

	.PARAMETER Show
	Show most used apps on Start

	.EXAMPLE
	MostUsedStartApps -Hide

	.EXAMPLE
	MostUsedStartApps -Show

	.NOTES
	Current user
#>
function MostUsedStartApps
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoInstrumentation -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps -Force -ErrorAction Ignore

	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoInstrumentation
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoInstrumentation

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowFrequentList -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowFrequentList -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Recommended section on Start

	.PARAMETER Hide
	Hide recommended section on Start

	.PARAMETER Show
	Show the Recommended section on Start

	.EXAMPLE
	StartRecommendedSection -Hide

	.EXAMPLE
	StartRecommendedSection -Show

	.NOTES
	Current user
#>
function StartRecommendedSection
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecommendedSection -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name HideRecommendedSection
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecommendedSection

	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Education -Name IsEducationEnvironment -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\PolicyManager\current\device\Start -Name HideRecommendedSection -Force -ErrorAction Ignore

	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoRecentDocsHistory

	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name HideRecentlyAddedApps

	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name ShowOrHideMostUsedApps

	Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList, NoInstrumentation -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoInstrumentation
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoStartMenuMFUprogramsList
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoInstrumentation

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# The Recommended section is made of the lists that other functions show or hide: tell which of their choices are changed
	$ShowRecentList = [Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start", "ShowRecentList", $null)
	$ShowFrequentList = [Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Start", "ShowFrequentList", $null)
	$IrisRecommendations = [Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced", "Start_IrisRecommendations", $null)
	$ChangedFunctions = @()
	if ($Hide)
	{
		# Most used apps are shown only if that was turned on
		if ($ShowFrequentList -eq 1)
		{
			$ChangedFunctions += "MostUsedStartApps"
		}
	}
	else
	{
		# Recently added apps and recommendations are hidden only if that was turned off
		if ($ShowRecentList -eq 0)
		{
			$ChangedFunctions += "RecentlyAddedStartApps"
		}
		if ($IrisRecommendations -eq 0)
		{
			$ChangedFunctions += "StartRecommendationsTips"
		}
		# Most used apps are hidden unless that was turned on
		if ($ShowFrequentList -ne 1)
		{
			$ChangedFunctions += "MostUsedStartApps"
		}
	}
	if ($ChangedFunctions)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -Verbose
		Write-Error -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -ErrorAction SilentlyContinue
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			# Hide recently added apps on Start
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowRecentList -PropertyType DWord -Value 0 -Force
			# Hide most used apps on Start
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowFrequentList -PropertyType DWord -Value 0 -Force
			# Hide recommendations for tips, shortcuts, new apps, and more on Start
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_IrisRecommendations -PropertyType DWord -Value 0 -Force
			# Hide recommended files on Start, recent files in File Explorer, and items in jump lists
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_TrackDocs -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			# Show recently added apps on Start
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowRecentList -Force -ErrorAction Ignore
			# Show most used apps on Start
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start -Name ShowFrequentList -PropertyType DWord -Value 1 -Force
			# Show recommendations for tips, shortcuts, new apps, and more on Start
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_IrisRecommendations -Force -ErrorAction Ignore
			# Show recommended files on Start, recent files in File Explorer, and items in jump lists
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_TrackDocs -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Recommendations for tips, shortcuts, new apps, and more on Start

	.PARAMETER Hide
	Hide recommendations for tips, shortcuts, new apps, and more on Start

	.PARAMETER Show
	Show recommendations for tips, shortcuts, new apps, and more on Start

	.EXAMPLE
	StartRecommendationsTips -Hide

	.EXAMPLE
	StartRecommendationsTips -Show

	.NOTES
	Current user
#>
function StartRecommendationsTips
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_IrisRecommendations -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_IrisRecommendations -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Microsoft account-related notifications on Start

	.PARAMETER Hide
	Hide Microsoft account-related notifications on Start

	.PARAMETER Show
	Show Microsoft account-related notifications on Start

	.EXAMPLE
	StartAccountNotifications -Hide

	.EXAMPLE
	StartAccountNotifications -Show

	.NOTES
	Current user
#>
function StartAccountNotifications
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_AccountNotifications -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name Start_AccountNotifications -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Mobile device on Start

	.PARAMETER Hide
	Hide mobile device on Start

	.PARAMETER Show
	Show mobile device on Start

	.EXAMPLE
	StartMobileDevice -Hide

	.EXAMPLE
	StartMobileDevice -Show

	.NOTES
	Current user
#>
function StartMobileDevice
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	if ((Get-Process -Name Start11Srv, StartMenu -ErrorAction Ignore) -or ((Get-Process -Name explorer -ErrorAction Ignore).Modules | Where-Object -FilterScript {$_.ModuleName -like "StartAllBack*.dll"}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.CustomStartMenuFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# The pane belongs to the Phone Link app: without the app there is nothing to show or to hide
	if (-not (Get-AppxPackage -Name Microsoft.YourPhone))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.PackageNotInstalled -f $Localization.PhoneLink), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.PackageNotInstalled -f $Localization.PhoneLink), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe -Name IsEnabled -PropertyType DWord -Value 0 -Force
		}
		"Show"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Start\Companions\Microsoft.YourPhone_8wekyb3d8bbwe -Name IsEnabled -PropertyType DWord -Value 1 -Force
		}
	}
}
#endregion UI & Personalization

#region OneDrive

<#
	.SYNOPSIS
	OneDrive

	.PARAMETER Uninstall
	Uninstall OneDrive

	.PARAMETER Install
	Install OneDrive for the current user

	.PARAMETER AllUsers
	Install OneDrive for all users to %ProgramFiles% depending on which installer is triggered. Used with the Install parameter

	.EXAMPLE
	OneDrive -Uninstall

	.EXAMPLE
	OneDrive -Install

	.EXAMPLE
	OneDrive -Install -AllUsers

	.NOTES
	The OneDrive user folder won't be removed if any files are found there

	.NOTES
	Machine-wide
#>
function OneDrive
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Uninstall"
		)]
		[switch]
		$Uninstall,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Install"
		)]
		[switch]
		$Install,

		[switch]
		$AllUsers
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive -Name DisableFileSyncNGSC -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\OneDrive -Name DisableFileSyncNGSC

	# OneDrive registers its photos app as a program of its own, with its own uninstaller. The uninstaller of OneDrive leaves it,
	# and with it the files, the tasks and the services the two share, so it is uninstalled wherever OneDrive itself is not installed.
	# A record whose uninstaller is gone is removed: it uninstalls nothing, it makes Windows believe that OneDrive is still installed,
	# and the one of the photos app for all users makes the uninstaller of OneDrive of the current user do nothing
	$UninstallOrphanedPhotos = {
		$UninstallKeys = @(
			"HKCU:\Software\Microsoft\Windows\CurrentVersion\Uninstall",
			"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall",
			"HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall"
		)
		foreach ($UninstallKey in $UninstallKeys)
		{
			$PhotosUninstallString = (Get-ItemProperty -Path "$UninstallKey\ODPhotosOneDriveSetup.exe" -ErrorAction Ignore).UninstallString
			if ($PhotosUninstallString -and (-not (Test-Path -Path "$UninstallKey\OneDriveSetup.exe")))
			{
				[string[]]$PhotosSetup = ($PhotosUninstallString -replace("\s*/", ",/")).Split(",").Trim()
				if (Test-Path -Path ($PhotosSetup[0] -replace '"', ""))
				{
					Start-Process -FilePath $PhotosSetup[0] -ArgumentList ($PhotosSetup | Select-Object -Skip 1) -Wait
				}
			}

			foreach ($Record in @("OneDriveSetup.exe", "ODPhotosOneDriveSetup.exe"))
			{
				$RecordUninstallString = (Get-ItemProperty -Path "$UninstallKey\$Record" -ErrorAction Ignore).UninstallString
				if ($RecordUninstallString -and (-not (Test-Path -Path (($RecordUninstallString -replace("\s*/", ",/")).Split(",")[0].Trim() -replace '"', ""))))
				{
					Remove-Item -Path "$UninstallKey\$Record" -Recurse -Force -ErrorAction Ignore
				}
			}
		}
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Uninstall"
		{
			# Get OneDrive's uninstall string
			$UninstallString = ([xml](Get-Package -Name "Microsoft OneDrive" -ProviderName Programs -ErrorAction Ignore).SwidTagText).SoftwareIdentity.Meta.UninstallString
			if (-not $UninstallString)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.OneDriveNotInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.OneDriveNotInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			# Check whether user is logged into OneDrive (Microsoft account)
			$UserEmailPersonal = Get-ItemProperty -Path HKCU:\Software\Microsoft\OneDrive\Accounts\Personal -Name UserEmail -ErrorAction Ignore
			$UserEmailBusiness = Get-ItemProperty -Path HKCU:\Software\Microsoft\OneDrive\Accounts\Business1 -Name UserEmail -ErrorAction Ignore
			if ($UserEmailPersonal -or $UserEmailBusiness)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.OneDriveAccountUsageFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.OneDriveAccountUsageFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.UninstallingApplication -f "OneDrive") -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			# OneDrive.Sync.Service and OneDriveUpdaterService belong to OneDrive installed for all users
			Stop-Process -Name OneDrive, OneDriveSetup, FileCoAuth, OneDrive.Sync.Service, OneDriveUpdaterService -Force -ErrorAction Ignore

			# Getting link to the OneDriveSetup.exe and its argument(s)
			[string[]]$OneDriveSetup = ($UninstallString -replace("\s*/", ",/")).Split(",").Trim()
			# A photos app left by another OneDrive, the one for all users, makes the uninstaller of OneDrive of the current user do nothing
			& $UninstallOrphanedPhotos

			# The uninstaller is gone if the files of OneDrive were removed by hand
			if (Test-Path -Path ($OneDriveSetup[0] -replace '"', ""))
			{
				Start-Process -FilePath $OneDriveSetup[0] -ArgumentList ($OneDriveSetup | Select-Object -Skip 1) -Wait
			}

			# The photos app of the OneDrive that has just been uninstalled
			& $UninstallOrphanedPhotos

			# The sync service may be started again while the uninstallers work, and a running one holds the files of the OneDrive folder
			Stop-Process -Name OneDrive.Sync.Service, OneDriveUpdaterService -Force -ErrorAction Ignore

			# Getting OneDrive folder path
			$OneDriveFolder = (Split-Path -Path (Split-Path -Path $OneDriveSetup[0] -Parent)) -replace '"', ""

			# Get the OneDrive user folder path and remove it if it doesn't contain any user files
			if ($env:OneDrive -and (Test-Path -Path $env:OneDrive))
			{
				# The files OneDrive keeps in the folder for itself do not count: the settings of the folder icon and its own mark. Both are hidden.
				# Another hidden file or folder is the user's, and the folder is not removed with it
				$UserFiles = Get-ChildItem -Path $env:OneDrive -Force -ErrorAction Ignore | Where-Object -FilterScript {
					-not (($_.Attributes -band [System.IO.FileAttributes]::Hidden) -and (($_.Name -eq "desktop.ini") -or ($_.Name -like ".849C9593-D756-4E56-8D6E-42412F2A707B*")))
				}
				if (-not $UserFiles)
				{
					Remove-Item -Path $env:OneDrive -Recurse -Force -ErrorAction Ignore
				}
				else
				{
					# That means that some files are left
					Start-Process -FilePath "$env:SystemRoot\explorer.exe" -ArgumentList $env:OneDrive
				}
			}

			# Do not restart File Explorer process automatically if it stops in order to unload libraries
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name AutoRestartShell -PropertyType DWord -Value 0 -Force
			# Kill all explorer instances in case "launch folder windows in a separate process" enabled
			Get-Process -Name explorer | Stop-Process -Force

			Write-Information -MessageData "" -InformationAction Continue
			# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
			Write-Verbose -Message ([WinAPI.GetStrings]::GetString(12612)) -Verbose

			Start-Sleep -Seconds 3

			# Restart File Explorer process automatically if it stops in order to unload libraries
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name AutoRestartShell -PropertyType DWord -Value 1 -Force

			Get-Process -Name UserOOBEBroker -ErrorAction Ignore | Stop-Process -Force

			# Make sure that the path is the OneDrive folder indeed ("Microsoft OneDrive" or "OneDrive")
			# If the uninstall string points to e.g. %SystemRoot%\SysWOW64\OneDriveSetup.exe, the path is %SystemRoot%, and it must not be removed
			if ($OneDriveFolder -and ((Split-Path -Path $OneDriveFolder -Leaf) -match "OneDrive$"))
			{
				# Unregister the OneDrive shell extension
				Get-ChildItem -Path "$OneDriveFolder\*\FileSyncShell64.dll" -Force -ErrorAction Ignore | ForEach-Object -Process {
					Start-Process -FilePath "$env:SystemRoot\System32\regsvr32.exe" -ArgumentList "/u /s `"$($_.FullName)`"" -Wait
				}

				Remove-Item -Path $OneDriveFolder -Force -Recurse -ErrorAction Ignore
			}

			# We need to wait for a few seconds to let explorer launch, otherwise it will fail to do so
			Start-Process -FilePath "$env:SystemRoot\explorer.exe"

			Write-Information -MessageData "" -InformationAction Continue
			# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
			Write-Verbose -Message ([WinAPI.GetStrings]::GetString(12612)) -Verbose

			Start-Sleep -Seconds 3

			Remove-ItemProperty -Path HKCU:\Environment -Name OneDrive, OneDriveConsumer -Force -ErrorAction Ignore
			Unregister-ScheduledTask -TaskName *OneDrive* -Confirm:$false -ErrorAction Ignore
			# "$env:LOCALAPPDATA\Microsoft\OneAuth" is not removed: it keeps the sign-in of the other Microsoft apps too, and the uninstaller of OneDrive leaves it
			$Path = @(
				"$env:LOCALAPPDATA\OneDrive",
				"$env:LOCALAPPDATA\Microsoft\OneDrive",
				"$env:APPDATA\Microsoft\Windows\Start Menu\Programs\OneDrive.lnk",
				"$env:ProgramData\Microsoft OneDrive",
				"$env:ProgramFiles\Microsoft OneDrive",
				"$env:SystemDrive\OneDriveTemp",
				"HKCU:\Software\Microsoft\OneDrive"
			)
			Remove-Item -Path $Path -Recurse -Force -ErrorAction Ignore

			# The records of OneDrive whose files have just been removed
			& $UninstallOrphanedPhotos

			# What may be left of OneDrive installed for all users: the updater service and the version of OneDrive in the registry.
			# The installer that comes with Windows reads that version, says that a newer OneDrive is installed, and installs nothing.
			# Nothing is removed if another OneDrive is still installed: the one for all users, after the one of the current user was removed
			if (-not (Get-Package -Name "Microsoft OneDrive" -ProviderName Programs -Force -ErrorAction Ignore))
			{
				if (Get-Service -Name "OneDrive Updater Service" -ErrorAction Ignore)
				{
					Start-Process -FilePath "$env:SystemRoot\System32\sc.exe" -ArgumentList "delete `"OneDrive Updater Service`"" -WindowStyle Hidden -Wait
				}
				Remove-Item -Path HKLM:\SOFTWARE\Microsoft\OneDrive, HKLM:\SOFTWARE\WOW6432Node\Microsoft\OneDrive -Recurse -Force -ErrorAction Ignore
			}

			# A new user gets OneDrive at the first sign-in: Windows runs its installer from the "Run" key of the default profile.
			# Without this an uninstalled OneDrive comes back with every new account
			$DefaultProfile = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList" -Name Default
			$Process = Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "load HKU\Sophia_DefaultProfile `"$DefaultProfile\NTUSER.DAT`"" -WindowStyle Hidden -Wait -PassThru
			if ($Process.ExitCode -eq 0)
			{
				Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "delete HKU\Sophia_DefaultProfile\Software\Microsoft\Windows\CurrentVersion\Run /v OneDriveSetup /f" -WindowStyle Hidden -Wait
				Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "unload HKU\Sophia_DefaultProfile" -WindowStyle Hidden -Wait
			}
		}
		"Install"
		{
			$OneDrive = Get-Package -Name "Microsoft OneDrive" -ProviderName Programs -Force -ErrorAction Ignore
			if ($OneDrive)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.OneDriveInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.OneDriveInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.InstallingApplication -f "OneDrive") -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			# OneDrive removed by its own uninstaller, from the Windows settings for example, leaves its photos app,
			# and with it the files, the services and the version of OneDrive in the registry.
			# The installer reads that version, says that a newer OneDrive is installed, and installs nothing
			& $UninstallOrphanedPhotos
			Stop-Process -Name OneDrive.Sync.Service, OneDriveUpdaterService -Force -ErrorAction Ignore
			if (Get-Service -Name "OneDrive Updater Service" -ErrorAction Ignore)
			{
				Start-Process -FilePath "$env:SystemRoot\System32\sc.exe" -ArgumentList "delete `"OneDrive Updater Service`"" -WindowStyle Hidden -Wait
			}
			Unregister-ScheduledTask -TaskName *OneDrive* -Confirm:$false -ErrorAction Ignore
			Get-ChildItem -Path "$env:ProgramFiles\Microsoft OneDrive\*\FileSyncShell64.dll" -Force -ErrorAction Ignore | ForEach-Object -Process {
				Start-Process -FilePath "$env:SystemRoot\System32\regsvr32.exe" -ArgumentList "/u /s `"$($_.FullName)`"" -Wait
			}
			# File Explorer holds the library of the removed OneDrive until it is restarted, so that one file stays. It does not stop the installer
			Remove-Item -Path "$env:ProgramFiles\Microsoft OneDrive", HKLM:\SOFTWARE\Microsoft\OneDrive, HKLM:\SOFTWARE\WOW6432Node\Microsoft\OneDrive, HKCU:\Software\Microsoft\OneDrive -Recurse -Force -ErrorAction Ignore

			if (Test-Path -Path $env:SystemRoot\System32\OneDriveSetup.exe)
			{
				if ($AllUsers)
				{
					# Install OneDrive for all users to %ProgramFiles%
					# "-Wait" waits for the processes the installer starts too, and OneDrive that it starts keeps running
					$Process = Start-Process -FilePath "$env:SystemRoot\System32\OneDriveSetup.exe" -ArgumentList "/allusers" -PassThru
					$Process.WaitForExit()
				}
				else
				{
					# Without an argument the installer installs OneDrive for all users as soon as it has administrator rights, and the script always has them.
					# "/thfirstsetup" is what Windows runs the installer with at the first sign-in of a user: OneDrive is installed for that user only
					$Process = Start-Process -FilePath "$env:SystemRoot\System32\OneDriveSetup.exe" -ArgumentList "/thfirstsetup" -PassThru
					$Process.WaitForExit()
				}
			}
			else
			{
				try
				{
					# Downloading the latest OneDrive installer 64-bit
					# https://go.microsoft.com/fwlink/p/?LinkID=844652
					$Parameters = @{
						Uri                      = "https://g.live.com/1rewlive5skydrive/OneDriveProductionV2"
						UseBasicParsing          = $true
						ConnectionTimeoutSeconds = 5
						OperationTimeoutSeconds  = 90
						Verbose                  = $true
					}
					# The feed lists the build for everyone and newer builds that are offered to a part of the users only: "throttle" is that part in percent.
					# The build for everyone is taken, OneDrive updates itself afterwards
					$OneDriveUpdates = (Invoke-RestMethod @Parameters).root.update
					$OneDriveUpdate = $OneDriveUpdates | Where-Object -FilterScript {$_.throttle -eq "100"} | Select-Object -First 1
					if (-not $OneDriveUpdate)
					{
						$OneDriveUpdate = $OneDriveUpdates | Select-Object -First 1
					}
					$OneDriveBinary = $OneDriveUpdate.amd64binary
					$OneDriveURL = $OneDriveBinary.url

					$DownloadsFolder = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{374DE290-123F-4565-9164-39C4925E467B}"
					$Parameters = @{
						Uri                      = $OneDriveURL
						OutFile                  = "$DownloadsFolder\OneDriveSetup.exe"
						UseBasicParsing          = $true
						ConnectionTimeoutSeconds = 5
						OperationTimeoutSeconds  = 90
						Verbose                  = $true
					}
					Invoke-WebRequest @Parameters

					# The feed tells the SHA-256 hash of the installer. The installer is run with administrator rights, so a file that differs is not run
					if ($OneDriveBinary.sha256hash)
					{
						$OneDriveHash = [System.BitConverter]::ToString([System.Convert]::FromBase64String($OneDriveBinary.sha256hash)).Replace("-", "")
						if ((Get-FileHash -Path "$DownloadsFolder\OneDriveSetup.exe" -Algorithm SHA256).Hash -ne $OneDriveHash)
						{
							Remove-Item -Path "$DownloadsFolder\OneDriveSetup.exe" -Force
							throw [System.Net.Http.HttpRequestException]::new("The hash of the downloaded OneDriveSetup.exe differs from the one in the feed")
						}
					}

					if ($AllUsers)
					{
						# Install OneDrive for all users to %ProgramFiles%
						$Process = Start-Process -FilePath "$DownloadsFolder\OneDriveSetup.exe" -ArgumentList "/allusers" -PassThru
						$Process.WaitForExit()
					}
					else
					{
						# Without an argument the installer installs OneDrive for all users as soon as it has administrator rights, and the script always has them.
						# "/thfirstsetup" is what Windows runs the installer with at the first sign-in of a user: OneDrive is installed for that user only
						$Process = Start-Process -FilePath "$DownloadsFolder\OneDriveSetup.exe" -ArgumentList "/thfirstsetup" -PassThru
						$Process.WaitForExit()
					}

					Start-Sleep -Seconds 3

					Get-Process -Name OneDriveSetup -ErrorAction Ignore | Stop-Process -Force
					Remove-Item -Path "$DownloadsFolder\OneDriveSetup.exe" -Force
				}
				catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
				{
					# A part of the file that was downloaded before the connection broke is not left behind
					if ($Parameters.OutFile)
					{
						Remove-Item -Path $Parameters.OutFile -Force -ErrorAction Ignore
					}

					Write-Information -MessageData "" -InformationAction Continue
					Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
					Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

					return
				}
			}

			# OneDrive that backs up the pictures keeps the screenshots (Windows+PrtScr, Windows+Shift+S) in its own folder, and that location outlives OneDrive.
			# A location the user has chosen is left alone
			$Screenshots = (Get-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{B7BEDE81-DF94-4682-A7D8-57A52620B86F}" -ErrorAction Ignore)."{B7BEDE81-DF94-4682-A7D8-57A52620B86F}"
			if ($Screenshots -match "\\OneDrive")
			{
				Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{B7BEDE81-DF94-4682-A7D8-57A52620B86F}" -Force -ErrorAction Ignore
			}

			# A new user gets OneDrive at the first sign-in: Windows runs its installer from the "Run" key of the default profile.
			# Uninstalling OneDrive removes that record, so it is put back
			if (Test-Path -Path $env:SystemRoot\System32\OneDriveSetup.exe)
			{
				$DefaultProfile = Get-ItemPropertyValue -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList" -Name Default
				$Process = Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "load HKU\Sophia_DefaultProfile `"$DefaultProfile\NTUSER.DAT`"" -WindowStyle Hidden -Wait -PassThru
				if ($Process.ExitCode -eq 0)
				{
					Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "add HKU\Sophia_DefaultProfile\Software\Microsoft\Windows\CurrentVersion\Run /v OneDriveSetup /t REG_SZ /d `"$env:SystemRoot\System32\OneDriveSetup.exe /thfirstsetup`" /f" -WindowStyle Hidden -Wait
					Start-Process -FilePath "$env:SystemRoot\System32\reg.exe" -ArgumentList "unload HKU\Sophia_DefaultProfile" -WindowStyle Hidden -Wait
				}
			}

			Get-ScheduledTask -TaskName "OneDrive* Update*" -ErrorAction Ignore | Enable-ScheduledTask | Start-ScheduledTask
		}
	}
}
#endregion OneDrive

#region WSL

<#
	.SYNOPSIS
	Install Windows Subsystem for Linux (WSL) and a Linux distribution selected in a pop-up form

	.EXAMPLE
	Install-WSL

	.NOTES
	The "Receive updates for other Microsoft products" setting will be enabled automatically to receive kernel updates

	.NOTES
	Machine-wide
#>
function Install-WSL
{
	try
	{
		# https://github.com/microsoft/WSL/blob/master/distributions/DistributionInfo.json
		$Parameters = @{
			Uri                      = "https://raw.githubusercontent.com/microsoft/WSL/refs/heads/master/distributions/DistributionInfo.json"
			UseBasicParsing          = $true
			ConnectionTimeoutSeconds = 5
			OperationTimeoutSeconds  = 90
			Verbose                  = $true
		}
		$Distributions = Invoke-RestMethod @Parameters
	}
	catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# ModernDistributions is an object of distribution families, each containing an array of distributions. ForEach-Object unrolls the arrays into a flat list
	$Distributions = $Distributions.ModernDistributions.PSObject.Properties | ForEach-Object -Process {$_.Value}

	# Distributions already installed for the current user
	$InstalledDistributions = @(Get-ChildItem -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss -ErrorAction Ignore | ForEach-Object -Process {$_.GetValue("DistributionName")})

	Add-Type -AssemblyName PresentationCore, PresentationFramework

	[xml]$XAML = @'
<Window
	xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
	xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
	Width="300" Height="600" MinWidth="300" MinHeight="400"
	WindowStartupLocation="CenterScreen" Topmost="True"
	FontFamily="Segoe UI" FontSize="14" Background="#F3F3F3">
	<Window.Resources>
		<Style TargetType="RadioButton">
			<Setter Property="VerticalContentAlignment" Value="Center"/>
		</Style>
	</Window.Resources>
	<Grid>
		<Grid.RowDefinitions>
			<RowDefinition Height="*"/>
			<RowDefinition Height="Auto"/>
		</Grid.RowDefinitions>
		<ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto">
			<StackPanel Name="PanelDistributions" Margin="16,8"/>
		</ScrollViewer>
		<Border Grid.Row="1" Background="#FFFFFF" BorderBrush="#E0E0E0" BorderThickness="0,1,0,0" Padding="16,12">
			<Button Name="ButtonInstall" HorizontalAlignment="Right" Padding="24,6" IsEnabled="False"/>
		</Border>
	</Grid>
</Window>
'@

	$Form = [System.Windows.Markup.XamlReader]::Load((New-Object -TypeName System.Xml.XmlNodeReader -ArgumentList $XAML))

	$PanelDistributions = $Form.FindName("PanelDistributions")
	$ButtonInstall      = $Form.FindName("ButtonInstall")

	$Form.Title            = "WSL"
	$ButtonInstall.Content = $Localization.Install

	# The button is enabled only when a distribution is selected
	$UpdateState = {
		$ButtonInstall.IsEnabled = [bool]($PanelDistributions.Children | Where-Object -FilterScript {$_.IsChecked})
	}

	foreach ($Distribution in $Distributions)
	{
		$TextBlockFriendlyName = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockFriendlyName.Text = $Distribution.FriendlyName

		$TextBlockName = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockName.Text = $Distribution.Name
		$TextBlockName.FontSize = 12
		$TextBlockName.Foreground = "#808080"

		$StackPanel = New-Object -TypeName System.Windows.Controls.StackPanel
		$StackPanel.Margin = "6,0,0,0"
		$StackPanel.Children.Add($TextBlockFriendlyName) | Out-Null
		$StackPanel.Children.Add($TextBlockName) | Out-Null

		$RadioButton = New-Object -TypeName System.Windows.Controls.RadioButton
		$RadioButton.Margin = "0,4"
		$RadioButton.Content = $StackPanel
		$RadioButton.Tag = $Distribution
		# Already installed distributions are shown but cannot be selected
		$RadioButton.IsEnabled = $Distribution.Name -notin $InstalledDistributions
		$RadioButton.Add_Checked($UpdateState)

		$PanelDistributions.Children.Add($RadioButton) | Out-Null
	}

	$ButtonInstall.Add_Click({$Form.DialogResult = $true})

	# Force move the WPF form to the foreground
	$Form.Add_Loaded({$Form.Activate()})

	$Form.ShowDialog() | Out-Null

	# Emulate sending the Backspace key to prevent the console window from freezing
	Send-ConsoleBackspace

	# The window was closed without choosing a distribution
	if (-not $Form.DialogResult)
	{
		return
	}

	$SelectedDistribution = ($PanelDistributions.Children | Where-Object -FilterScript {$_.IsChecked}).Tag

	Write-Verbose -Message $SelectedDistribution.FriendlyName -Verbose

	Start-Process -FilePath "$env:SystemRoot\System32\wsl.exe" -ArgumentList @("--install", "--distribution", $SelectedDistribution.Name) -Wait

	# Receive updates for other Microsoft products when you update Windows
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name AllowMUUpdateService -PropertyType DWord -Value 1 -Force

	# Check for updates
	& "$env:SystemRoot\System32\UsoClient.exe" StartInteractiveScan
}
#endregion WSL

#region System

<#
	.SYNOPSIS
	Install the latest Microsoft Visual C++ Redistributable Packages 2017–2026 (x86/x64)

	.EXAMPLE
	Install-VCRedist

	.LINK
	https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist

	.NOTES
	Machine-wide
#>
function Install-VCRedist
{
	# Get latest Visual C++ Redistributable Packages build version
	# https://github.com/ScoopInstaller/Extras/blob/master/bucket/vcredist2022.json
	try
	{
		$Parameters = @{
			Uri                      = "https://raw.githubusercontent.com/ScoopInstaller/Extras/refs/heads/master/bucket/vcredist2022.json"
			UseBasicParsing          = $true
			ConnectionTimeoutSeconds = 5
			OperationTimeoutSeconds  = 90
			Verbose                  = $true
		}
		$LatestVCRedistVersion = (Invoke-RestMethod @Parameters).version
	}
	catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	$DownloadsFolder = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{374DE290-123F-4565-9164-39C4925E467B}"

	foreach ($Architecture in @("x64", "x86"))
	{
		# Get the installed vc_redist with the highest version
		$CurrentVCRedist = Get-Item -Path "$env:ProgramData\Package Cache\*\vc_redist.$($Architecture).exe" -ErrorAction Ignore |
			Sort-Object -Property {[System.Version]$_.VersionInfo.FileVersion} -Descending | Select-Object -First 1

		# Proceed if redistributable is not installed or the installed build is lower than the available one
		if ((-not $CurrentVCRedist) -or ([System.Version]$LatestVCRedistVersion -gt [System.Version]$CurrentVCRedist.VersionInfo.FileVersion))
		{
			try
			{
				$Parameters = @{
					Uri                      = "https://aka.ms/vc14/vc_redist.$($Architecture).exe"
					OutFile                  = "$DownloadsFolder\vc_redist.$($Architecture).exe"
					UseBasicParsing          = $true
					ConnectionTimeoutSeconds = 5
					OperationTimeoutSeconds  = 90
					Verbose                  = $true
				}
				Invoke-WebRequest @Parameters
			}
			catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
			{
				# A part of the file that was downloaded before the connection broke is not left behind
				if ($Parameters.OutFile)
				{
					Remove-Item -Path $Parameters.OutFile -Force -ErrorAction Ignore
				}

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			# A download that broke off can leave a part of the file without any error, and the installer is run with administrator rights:
			# it is run only if it has a valid signature of Microsoft
			$Signature = Get-AuthenticodeSignature -FilePath "$DownloadsFolder\vc_redist.$($Architecture).exe" -ErrorAction Ignore
			if ((-not $Signature) -or ($Signature.Status -ne "Valid") -or ($Signature.SignerCertificate.Subject -notmatch "O=Microsoft Corporation"))
			{
				Remove-Item -Path "$DownloadsFolder\vc_redist.$($Architecture).exe" -Force -ErrorAction Ignore

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.InstallingApplication -f "Visual C++ Redistributable $($Architecture) $LatestVCRedistVersion") -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Start-Process -FilePath "$DownloadsFolder\vc_redist.$($Architecture).exe" -ArgumentList "/install /passive /norestart" -Wait

			# PowerShell 5.1 (7.7 too) interprets 8.3 file name literally, if an environment variable contains a non-Latin word
			# https://github.com/PowerShell/PowerShell/issues/21070
			$Paths = @(
				"$DownloadsFolder\vc_redist.$($Architecture).exe",
				"$env:TEMP\dd_vcredist_*.log"
			)
			Get-ChildItem -Path $Paths -Force -ErrorAction Ignore | Remove-Item -Force -ErrorAction Ignore
		}
		else
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.PackageIsInstalled -f "Microsoft Visual C++ Redistributable Packages 2017-2026 $($Architecture) $LatestVCRedistVersion") -Verbose
			Write-Error -Message ($Localization.PackageIsInstalled -f "Microsoft Visual C++ Redistributable Packages 2017-2026 $($Architecture) $LatestVCRedistVersion") -ErrorAction SilentlyContinue
		}
	}
}

<#
	.SYNOPSIS
	Install the latest .NET Desktop Runtime 10, 11

	.PARAMETER Runtimes
	Versions of .NET Desktop Runtime to install: NET10, NET11

	.EXAMPLE
	Install-DotNetRuntimes -Runtimes NET10, NET11

	.LINK
	https://dotnet.microsoft.com/en-us/download/dotnet

	.NOTES
	Machine-wide
#>
function Install-DotNetRuntimes
{
	[CmdletBinding()]
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Runtimes"
		)]
		[ValidateSet("NET10", "NET11")]
		[string[]]
		$Runtimes
	)

	$DownloadsFolder = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{374DE290-123F-4565-9164-39C4925E467B}"

	foreach ($Runtime in $Runtimes)
	{
		# Function call string for the current runtime only, e.g. "Install-DotNetRuntimes -Runtimes NET10"
		$FunctionCall = "{0} -{1} {2}" -f $MyInvocation.MyCommand.Name, $MyInvocation.BoundParameters.Keys.Trim(), $Runtime

		switch ($Runtime)
		{
			"NET10"
			{
				$NET = "10.0"
			}
			"NET11"
			{
				$NET = "11.0"
			}
		}

		try
		{
			# Get latest build version
			# https://github.com/dotnet/core/blob/main/release-notes/releases-index.json
			$Parameters = @{
				Uri                      = "https://builds.dotnet.microsoft.com/dotnet/release-metadata/releases-index.json"
				UseBasicParsing          = $true
				ConnectionTimeoutSeconds = 5
				OperationTimeoutSeconds  = 90
				Verbose                  = $true
			}
			$LatestNETVersion = ((Invoke-RestMethod @Parameters)."releases-index" | Where-Object -FilterScript {$_."channel-version" -eq $NET})."latest-release"
		}
		catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -Verbose
			Write-Error -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue

			continue
		}

		# Check whether .NET installed
		if (-not (Test-Path -Path "$env:ProgramData\Package Cache\*\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe"))
		{
			try
			{
				# Downloading .NET Desktop Runtime
				$Parameters = @{
					Uri                      = "https://builds.dotnet.microsoft.com/dotnet/WindowsDesktop/$LatestNETVersion/windowsdesktop-runtime-$LatestNETVersion-win-x64.exe"
					OutFile                  = "$DownloadsFolder\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe"
					UseBasicParsing          = $true
					ConnectionTimeoutSeconds = 5
					OperationTimeoutSeconds  = 90
					Verbose                  = $true
				}
				Invoke-WebRequest @Parameters
			}
			catch [System.Net.Http.HttpRequestException], [System.Threading.Tasks.TaskCanceledException], [System.AggregateException], [System.IO.IOException]
			{
				# A part of the file that was downloaded before the connection broke is not left behind
				if ($Parameters.OutFile)
				{
					Remove-Item -Path $Parameters.OutFile -Force -ErrorAction Ignore
				}

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -Verbose
				Write-Error -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue

				continue
			}

			# A download that broke off can leave a part of the file without any error, and the installer is run with administrator rights:
			# it is run only if it has a valid signature of Microsoft
			$Signature = Get-AuthenticodeSignature -FilePath "$DownloadsFolder\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe" -ErrorAction Ignore
			if ((-not $Signature) -or ($Signature.Status -ne "Valid") -or ($Signature.SignerCertificate.Subject -notmatch "O=Microsoft Corporation"))
			{
				Remove-Item -Path "$DownloadsFolder\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe" -Force -ErrorAction Ignore

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -Verbose
				Write-Error -Message (($Localization.NoConnectionEstablished -f $Parameters.Uri), ($Localization.RestartFunction -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue

				continue
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.InstallingApplication -f ".NET $LatestNETVersion") -Verbose
			Write-Information -MessageData "" -InformationAction Continue

			Start-Process -FilePath "$DownloadsFolder\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe" -ArgumentList "/install /passive /norestart" -Wait
		}
		else
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.PackageIsInstalled -f ".NET $LatestNETVersion"), ($Localization.FunctionSkipped -f $FunctionCall) -join " ") -Verbose
			Write-Error -Message (($Localization.PackageIsInstalled -f ".NET $LatestNETVersion"), ($Localization.FunctionSkipped -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue
		}

		# PowerShell 5.1 (7.7 too) interprets 8.3 file name literally, if an environment variable contains a non-Latin word
		# https://github.com/PowerShell/PowerShell/issues/21070
		$Paths = @(
			"$env:TEMP\Microsoft_Windows_Desktop_Runtime*.log",
			"$DownloadsFolder\windowsdesktop-runtime-$LatestNETVersion-win-x64.exe"
		)
		Get-ChildItem -Path $Paths -Force -ErrorAction Ignore | Remove-Item -Force -ErrorAction Ignore
	}
}

<#
	.SYNOPSIS
	Windows Sandbox

	.PARAMETER Disable
	Disable Windows Sandbox

	.PARAMETER Enable
	Enable Windows Sandbox

	.EXAMPLE
	WindowsSandbox -Enable

	.EXAMPLE
	WindowsSandbox -Disable

	.NOTES
	Machine-wide
#>
function WindowsSandbox
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	$EditionID = (Get-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion").EditionID
	if (($EditionID -notmatch "Professional") -and ($EditionID -notmatch "Enterprise") -and ($EditionID -notmatch "Education"))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.NoHomeWindowsEditionSupport -f $MyInvocation.Line.Trim()), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.NoHomeWindowsEditionSupport -f $MyInvocation.Line.Trim()), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Check whether x86 virtualization is enabled in the firmware
			$VirtualizationEnabled = (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_Processor).VirtualizationFirmwareEnabled -or (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_ComputerSystem).HypervisorPresent
			if (-not $VirtualizationEnabled)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.EnableHardwareVT, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.EnableHardwareVT, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			Enable-WindowsOptionalFeature -FeatureName Containers-DisposableClientVM -All -Online -NoRestart -Verbose
		}
		"Disable"
		{
			Disable-WindowsOptionalFeature -FeatureName Containers-DisposableClientVM -Online -NoRestart -Verbose
		}
	}
}

<#
	.SYNOPSIS
	Storage Sense

	.PARAMETER Enable
	Turn on Storage Sense

	.PARAMETER Disable
	Turn off Storage Sense

	.EXAMPLE
	StorageSense -Enable

	.EXAMPLE
	StorageSense -Disable

	.NOTES
	Current user
#>
function StorageSense
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\StorageSense -Name AllowStorageSenseGlobal -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\StorageSense -Name AllowStorageSenseGlobal

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy))
	{
		New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -ItemType Directory -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Turn on Storage Sense
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 01 -PropertyType DWord -Value 1 -Force

			# Turn on automatic cleanup of temporary system and app files
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 04 -PropertyType DWord -Value 1 -Force

			# Run Storage Sense every month
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 2048 -PropertyType DWord -Value 30 -Force
		}
		"Disable"
		{
			# Turn off Storage Sense
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 01 -PropertyType DWord -Value 0 -Force

			# Turn off automatic cleanup of temporary system and app files
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 04 -PropertyType DWord -Value 0 -Force

			# Run Storage Sense during low free disk space
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\StorageSense\Parameters\StoragePolicy -Name 2048 -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	The Windows 260-character path limit

	.PARAMETER Enable
	Enable Windows long path support to lift the 260-character path limit

	.PARAMETER Disable
	Disable Windows long path support, so paths are limited to 260 characters

	.EXAMPLE
	Win32LongPathsSupport -Enable

	.EXAMPLE
	Win32LongPathsSupport -Disable

	.NOTES
	Machine-wide
#>
function Win32LongPathsSupport
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem -Name LongPathsEnabled -PropertyType DWord -Value 1 -Force
			Add-Policy -Scope Computer -Path SYSTEM\CurrentControlSet\Control\FileSystem -Name LongPathsEnabled -Type DWORD -Value 1
		}
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem -Name LongPathsEnabled -PropertyType DWord -Value 0 -Force
			Remove-Policy -Scope Computer -Path SYSTEM\CurrentControlSet\Control\FileSystem -Name LongPathsEnabled
		}
	}
}

<#
	.SYNOPSIS
	The Stop error parameters when a BSoD occurs

	.PARAMETER Enable
	Display the Stop error parameters when a BSoD occurs

	.PARAMETER Disable
	Do not display the Stop error parameters when a BSoD occurs

	.EXAMPLE
	BSoDStopError -Enable

	.EXAMPLE
	BSoDStopError -Disable

	.NOTES
	Machine-wide
#>
function BSoDStopError
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl -Name DisplayParameters -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\CrashControl -Name DisplayParameters -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Delivery Optimization

	.PARAMETER Disable
	Turn off Delivery Optimization

	.PARAMETER Enable
	Turn on Delivery Optimization

	.EXAMPLE
	DeliveryOptimization -Disable

	.EXAMPLE
	DeliveryOptimization -Enable

	.NOTES
	Machine-wide
#>
function DeliveryOptimization
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization -Name DODownloadMode -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\DeliveryOptimization -Name DODownloadMode

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path Registry::HKEY_USERS\S-1-5-20\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Settings -Name DownloadMode -PropertyType DWord -Value 0 -Force
			Delete-DeliveryOptimizationCache -Force
		}
		"Enable"
		{
			New-ItemProperty -Path Registry::HKEY_USERS\S-1-5-20\SOFTWARE\Microsoft\Windows\CurrentVersion\DeliveryOptimization\Settings -Name DownloadMode -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Windows manages my default printer

	.PARAMETER Disable
	Do not let Windows manage my default printer

	.PARAMETER Enable
	Let Windows manage my default printer

	.EXAMPLE
	WindowsManageDefaultPrinter -Disable

	.EXAMPLE
	WindowsManageDefaultPrinter -Enable

	.NOTES
	Current user
#>
function WindowsManageDefaultPrinter
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	Remove-Policy -Scope User -Path "Software\Microsoft\Windows NT\CurrentVersion\Windows" -Name LegacyDefaultPrinterMode

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows" -Name LegacyDefaultPrinterMode -PropertyType DWord -Value 1 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Windows" -Name LegacyDefaultPrinterMode -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Optional features and Windows features

	.PARAMETER Uninstall
	Uninstall optional features and Windows features

	.PARAMETER Install
	Install optional features and Windows features

	.EXAMPLE
	OptionalFeatures -Uninstall

	.EXAMPLE
	OptionalFeatures -Install

	.NOTES
	The parameter only defines which checkboxes are checked by default: installed and missing features are displayed in the same window

	.NOTES
	Machine-wide
#>
function OptionalFeatures
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Uninstall"
		)]
		[switch]
		$Uninstall,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Install"
		)]
		[switch]
		$Install
	)

	# The following Windows features will be displayed
	[string[]]$CheckedFeatures = @(
		# Legacy Components
		"LegacyComponents",

		# Microsoft XPS Document Writer
		"Printing-XPSServices-Features",

		# Recall
		"Recall",

		# Media Features
		# If you want to leave "Multimedia settings" in the advanced settings of Power Options do not disable this feature
		"MediaPlayback"
	)

	# The following capabilities will be displayed
	[string[]]$CheckedCapabilities = @(
		# Steps Recorder
		"App.StepsRecorder*",

		# Internet Explorer mode
		"Browser.InternetExplorer*",

		# Windows Media Player
		# If you want to leave "Multimedia settings" element in the advanced settings of Power Options do not uninstall this feature
		"Media.WindowsMediaPlayer*"
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Servicing -Name LocalSourcePath, UseWindowsUpdate, RepairContentServerSource -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DoNotConnectToWindowsUpdateInternetLocations, DisableWindowsUpdateAccess -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name UseWUServer -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Uninstall"
		{
			# Installed features will be displayed with their checkboxes checked
			$CheckInstalled = $true
		}
		"Install"
		{
			# Missing features will be displayed with their checkboxes checked
			$CheckInstalled = $false
		}
	}

	Write-Information -MessageData "" -InformationAction Continue
	# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
	Write-Verbose -Message ([WinAPI.GetStrings]::GetString(12612)) -Verbose

	# Get-WindowsOptionalFeature without -FeatureName doesn't return DisplayName and Description, so query each found feature separately
	$Features = Get-WindowsOptionalFeature -Online | Where-Object -FilterScript {($_.FeatureName -in $CheckedFeatures) -and ($_.State -in @("Enabled", "EnablePending", "Disabled", "DisablePending"))} | ForEach-Object -Process {
		$Feature = Get-WindowsOptionalFeature -Online -FeatureName $_.FeatureName

		[PSCustomObject]@{
			Type        = "Feature"
			Name        = $Feature.FeatureName
			DisplayName = $Feature.DisplayName
			Description = $Feature.Description
			IsInstalled = $Feature.State -in @("Enabled", "EnablePending")
		}
	}

	# Get-WindowsCapability without -Name doesn't return DisplayName and Description, so query each found capability separately
	$WindowsCapabilities = Get-WindowsCapability -Online | Where-Object -FilterScript {$_.State -in @("Installed", "NotPresent")}
	$Capabilities = foreach ($Pattern in $CheckedCapabilities)
	{
		$WindowsCapabilities | Where-Object -FilterScript {$_.Name -like $Pattern} | ForEach-Object -Process {
			$Capability = Get-WindowsCapability -Online -Name $_.Name

			[PSCustomObject]@{
				Type        = "Capability"
				Name        = $Capability.Name
				DisplayName = $Capability.DisplayName
				Description = $Capability.Description
				IsInstalled = $Capability.State -eq "Installed"
			}
		}
	}

	$Items = @(@($Features) + @($Capabilities) | Sort-Object -Property DisplayName)

	# Nothing to uninstall for -Uninstall or nothing to install for -Install
	if (-not ($Items | Where-Object -FilterScript {$_.IsInstalled -eq $CheckInstalled}))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.NoWindowsCapabilitiesFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.NoWindowsCapabilitiesFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	Add-Type -AssemblyName PresentationCore, PresentationFramework

	[xml]$XAML = @'
<Window
	xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
	xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
	Width="550" Height="500" MinWidth="550" MinHeight="350"
	WindowStartupLocation="CenterScreen" Topmost="True"
	FontFamily="Segoe UI" FontSize="14" Background="#F3F3F3">
	<Window.Resources>
		<Style TargetType="CheckBox">
			<Setter Property="VerticalContentAlignment" Value="Center"/>
		</Style>
	</Window.Resources>
	<Grid>
		<Grid.RowDefinitions>
			<RowDefinition Height="*"/>
			<RowDefinition Height="Auto"/>
		</Grid.RowDefinitions>
		<ScrollViewer Grid.Row="0" VerticalScrollBarVisibility="Auto">
			<StackPanel Margin="16,8">
				<StackPanel Name="GroupUninstall" Margin="0,0,0,8">
					<TextBlock Name="TextBlockUninstall" FontWeight="SemiBold" Margin="0,4"/>
					<StackPanel Name="PanelUninstall"/>
				</StackPanel>
				<StackPanel Name="GroupInstall">
					<TextBlock Name="TextBlockInstall" FontWeight="SemiBold" Margin="0,4"/>
					<StackPanel Name="PanelInstall"/>
				</StackPanel>
			</StackPanel>
		</ScrollViewer>
		<Border Grid.Row="1" Background="#FFFFFF" BorderBrush="#E0E0E0" BorderThickness="0,1,0,0" Padding="16,12">
			<Button Name="ButtonApply" HorizontalAlignment="Right" Padding="24,6" IsEnabled="False"/>
		</Border>
	</Grid>
</Window>
'@

	$Form = [System.Windows.Markup.XamlReader]::Load((New-Object -TypeName System.Xml.XmlNodeReader -ArgumentList $XAML))

	$GroupUninstall     = $Form.FindName("GroupUninstall")
	$TextBlockUninstall = $Form.FindName("TextBlockUninstall")
	$PanelUninstall     = $Form.FindName("PanelUninstall")
	$GroupInstall       = $Form.FindName("GroupInstall")
	$TextBlockInstall   = $Form.FindName("TextBlockInstall")
	$PanelInstall       = $Form.FindName("PanelInstall")
	$ButtonApply        = $Form.FindName("ButtonApply")

	$Form.Title              = $Localization.WindowsCapabilitiesTitle
	$TextBlockUninstall.Text = $Localization.Uninstall
	$TextBlockInstall.Text   = $Localization.Install
	$ButtonApply.Content     = $Localization.Apply

	# The button is enabled only when at least one feature is checked in any group
	$UpdateState = {
		$ButtonApply.IsEnabled = [bool](@($PanelUninstall.Children) + @($PanelInstall.Children) | Where-Object -FilterScript {$_.IsChecked})
	}

	foreach ($Item in $Items)
	{
		$TextBlockDisplayName = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockDisplayName.Text = $Item.DisplayName

		$TextBlockName = New-Object -TypeName System.Windows.Controls.TextBlock
		$TextBlockName.Text = $Item.Name
		$TextBlockName.FontSize = 12
		$TextBlockName.Foreground = "#808080"

		$StackPanel = New-Object -TypeName System.Windows.Controls.StackPanel
		$StackPanel.Margin = "6,0,0,0"
		$StackPanel.Children.Add($TextBlockDisplayName) | Out-Null
		$StackPanel.Children.Add($TextBlockName) | Out-Null

		$CheckBox = New-Object -TypeName System.Windows.Controls.CheckBox
		$CheckBox.Margin = "0,4"
		$CheckBox.Content = $StackPanel
		# Localized feature description in the tooltip
		$CheckBox.ToolTip = $Item.Description
		# A checked checkbox means that the feature will be uninstalled in the first group or installed in the second one
		$CheckBox.IsChecked = $Item.IsInstalled -eq $CheckInstalled
		$CheckBox.Tag = $Item
		$CheckBox.Add_Click($UpdateState)

		if ($Item.IsInstalled)
		{
			$PanelUninstall.Children.Add($CheckBox) | Out-Null
		}
		else
		{
			$PanelInstall.Children.Add($CheckBox) | Out-Null
		}
	}

	# Hide a group if it has no features
	if ($PanelUninstall.Children.Count -eq 0)
	{
		$GroupUninstall.Visibility = "Collapsed"
	}
	if ($PanelInstall.Children.Count -eq 0)
	{
		$GroupInstall.Visibility = "Collapsed"
	}

	& $UpdateState

	$ButtonApply.Add_Click({$Form.DialogResult = $true})

	# Force move the WPF form to the foreground
	$Form.Add_Loaded({$Form.Activate()})

	$Form.ShowDialog() | Out-Null

	# Emulate sending the Backspace key to prevent the console window from freezing
	Send-ConsoleBackspace

	# The window was closed without pressing the button
	if (-not $Form.DialogResult)
	{
		return
	}

	$SelectedItems = @(@($PanelUninstall.Children) + @($PanelInstall.Children) | Where-Object -FilterScript {$_.IsChecked} | ForEach-Object -Process {$_.Tag})

	# Only capabilities are downloaded from Windows Update, so the connection is checked only if any of them is going to be installed
	if ($SelectedItems | Where-Object -FilterScript {($_.Type -eq "Capability") -and (-not $_.IsInstalled)})
	{
		# Any HTTP response, even an error status, means the server is reachable. Only a connection failure means it isn't
		$Parameters = @{
			Uri                      = "https://fe3cr.delivery.mp.microsoft.com/ClientWebService/client.asmx"
			Method                   = "Head"
			UseBasicParsing          = $true
			ConnectionTimeoutSeconds = 5
			OperationTimeoutSeconds  = 90
			Verbose                  = $true
		}
		try
		{
			Invoke-WebRequest @Parameters

			$IsReachable = $true
		}
		catch
		{
			# WebException in PowerShell 5.1 and HttpResponseException in PowerShell 7 have the Response property when the server responded
			$IsReachable = ($_.Exception.PSObject.Properties.Name -contains "Response") -and ($null -ne $_.Exception.Response)

			# The web service answers HEAD with "(400) Bad Request", which only means it's reachable, so remove this record from the list
			if ($IsReachable)
			{
				$Global:Error.RemoveAt(0)
			}
		}

		if (-not $IsReachable)
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
			Write-Error -Message (($Localization.NoConnectionEstablished -f "$($Parameters.Uri)"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

			# Everything else doesn't need an Internet connection, so only installing capabilities is skipped
			$SelectedItems = @($SelectedItems | Where-Object -FilterScript {($_.Type -ne "Capability") -or $_.IsInstalled})
		}
	}

	foreach ($Item in $SelectedItems)
	{
		Write-Verbose -Message $Item.DisplayName -Verbose

		try
		{
			switch ($Item.Type)
			{
				"Feature"
				{
					$Parameters = @{
						Online      = $true
						FeatureName = $Item.Name
						NoRestart   = $true
						ErrorAction = "Stop"
					}

					if ($Item.IsInstalled)
					{
						Disable-WindowsOptionalFeature @Parameters
					}
					else
					{
						# Enable all parent features too
						Enable-WindowsOptionalFeature @Parameters -All
					}
				}
				"Capability"
				{
					$Parameters = @{
						Online      = $true
						Name        = $Item.Name
						ErrorAction = "Stop"
					}

					if ($Item.IsInstalled)
					{
						Remove-WindowsCapability @Parameters
					}
					else
					{
						Add-WindowsCapability @Parameters
					}
				}
			}
		}
		catch
		{
			if ($Item.IsInstalled)
			{
				$OperationFailed = $Localization.WindowsCapabilitiesUninstallFailed
			}
			else
			{
				$OperationFailed = $Localization.WindowsCapabilitiesInstallFailed
			}

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($OperationFailed -f $Item.DisplayName, $_.Exception.Message), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
			Write-Error -Message (($OperationFailed -f $Item.DisplayName, $_.Exception.Message), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue
		}
	}
}

<#
	.SYNOPSIS
	Updates for other apps and services together with Windows updates

	.PARAMETER Enable
	Get updates for other apps and services together with Windows updates

	.PARAMETER Disable
	Do not get updates for other apps and services together with Windows updates

	.EXAMPLE
	UpdateMicrosoftProducts -Enable

	.EXAMPLE
	UpdateMicrosoftProducts -Disable

	.NOTES
	Machine-wide
#>
function UpdateMicrosoftProducts
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name AllowMUUpdateService -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name AllowMUUpdateService

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name AllowMUUpdateService -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name AllowMUUpdateService -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Notification when your PC requires a restart to finish updating

	.PARAMETER Show
	Notify me when a restart is required to finish updating

	.PARAMETER Hide
	Do not notify me when a restart is required to finish updating

	.EXAMPLE
	RestartNotification -Show

	.EXAMPLE
	RestartNotification -Hide

	.NOTES
	Machine-wide
#>
function RestartNotification
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetAutoRestartNotificationDisable -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetAutoRestartNotificationDisable

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name RestartNotificationsAllowed2 -PropertyType DWord -Value 1 -Force
		}
		"Hide"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name RestartNotificationsAllowed2 -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Restart as soon as possible to finish updating

	.PARAMETER Enable
	Restart as soon as possible to finish updating

	.PARAMETER Disable
	Don't restart as soon as possible to finish updating

	.EXAMPLE
	RestartDeviceAfterUpdate -Enable

	.EXAMPLE
	RestartDeviceAfterUpdate -Disable

	.NOTES
	Machine-wide
#>
function RestartDeviceAfterUpdate
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursEnd, ActiveHoursStart, SetActiveHours -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursEnd
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursStart
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetActiveHours

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name IsExpedited -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name IsExpedited -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Active hours

	.PARAMETER Automatically
	Automatically adjust active hours for me based on daily usage

	.PARAMETER Manually
	Manually adjust active hours

	.EXAMPLE
	ActiveHours -Automatically

	.EXAMPLE
	ActiveHours -Manually

	.NOTES
	Machine-wide
#>
function ActiveHours
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Automatically"
		)]
		[switch]
		$Automatically,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Manually"
		)]
		[switch]
		$Manually
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name NoAutoRebootWithLoggedOnUsers, AlwaysAutoRebootAtScheduledTime -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name NoAutoRebootWithLoggedOnUsers
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name AlwaysAutoRebootAtScheduledTime

	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursEnd, ActiveHoursStart, SetActiveHours -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursEnd
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ActiveHoursStart
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetActiveHours

	switch ($PSCmdlet.ParameterSetName)
	{
		"Automatically"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name SmartActiveHoursState -PropertyType DWord -Value 1 -Force
		}
		"Manually"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name SmartActiveHoursState -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Windows latest updates

	.PARAMETER Disable
	Do not get the latest updates as soon as they're available

	.PARAMETER Enable
	Get the latest updates as soon as they're available

	.EXAMPLE
	WindowsLatestUpdate -Disable

	.EXAMPLE
	WindowsLatestUpdate -Enable

	.NOTES
	Machine-wide
#>
function WindowsLatestUpdate
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name AllowOptionalContent, SetAllowOptionalContent -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name AllowOptionalContent
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetAllowOptionalContent

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name IsContinuousInnovationOptedIn -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name IsContinuousInnovationOptedIn -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Repair joining the Windows Insider Program

	.EXAMPLE
	Repair-WindowsInsider

	.NOTES
	Removes the policies that hide the Windows Insider Program page, turn preview builds off or pin the feature update version

	.NOTES
	Sets diagnostic data to optional and turns on the "Connected User Experiences and Telemetry" service (DiagTrack): the program requires both

	.NOTES
	Resets the Windows Insider settings of the device. A device that is in the program leaves it: join again in Settings

	.NOTES
	Machine-wide
#>
function Repair-WindowsInsider
{
	# The function sets diagnostic data to optional and turns on the "Connected User Experiences and Telemetry" service: tell if that changes what other functions have set
	$ChangedFunctions = @()
	if ([Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\DataCollection", "MaxTelemetryAllowed", $null) -eq 1)
	{
		$ChangedFunctions += "DiagnosticDataLevel"
	}
	if ((Get-Service -Name DiagTrack -ErrorAction Ignore).StartType -eq "Disabled")
	{
		$ChangedFunctions += "DiagTrackService"
	}
	if ($ChangedFunctions)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -Verbose
		Write-Error -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -ErrorAction SilentlyContinue
	}

	# Remove the policies that turn preview builds off
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds -Name AllowBuildPreview, EnableConfigFlighting, EnableExperimentation -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds -Name AllowBuildPreview
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds -Name EnableConfigFlighting
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PreviewBuilds -Name EnableExperimentation

	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ManagePreviewBuilds, ManagePreviewBuildsPolicyValue, BranchReadinessLevel -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ManagePreviewBuilds
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ManagePreviewBuildsPolicyValue
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name BranchReadinessLevel

	# Remove the policies that pin the feature update version
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersion, TargetReleaseVersionInfo, ProductVersion -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersion
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersionInfo
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ProductVersion

	# Remove the policy that keeps Windows from getting the settings of the program
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name DisableOneSettingsDownloads -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\DataCollection -Name DisableOneSettingsDownloads

	# The Windows Insider Program page doesn't let join without optional diagnostic data and the "Connected User Experiences and Telemetry" service
	DiagnosticDataLevel -Default
	DiagTrackService -Enable

	# Windows starts the Windows Insider Service and the Microsoft Account Sign-in Assistant itself when they are needed
	Get-Service -Name wisvc, wlidsvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"} | Set-Service -StartupType Manual

	# The scheduled tasks that get the settings of the program and of the features for the device
	Get-ScheduledTask -TaskPath "\Microsoft\Windows\Flighting\*" -TaskName RefreshCache, GovernedFeatureUsageProcessing, ReconcileConfigs, ReconcileFeatures, SafeguardsReconciliation, UsageDataFlushing, UsageDataReceiver, UsageDataReporting -ErrorAction Ignore | Enable-ScheduledTask

	# Reset the Windows Insider settings of the device, including the ones that hide the page or keep the device away from the servers of the program
	# Windows creates them again when the page is opened and when the device joins the program
	Stop-Service -Name wisvc -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\Account -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\Applicability -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\Cache -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\ClientState -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\Restricted -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\ToastNotification -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\WindowsSelfHost\UI -Recurse -Force -ErrorAction Ignore

	# Remove the channels of the program from Windows Update
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\SLS\Programs\WUMUDCat -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\SLS\Programs\RingExternal -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\SLS\Programs\RingPreview -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\SLS\Programs\RingInsiderSlow -Recurse -Force -ErrorAction Ignore
	Remove-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\SLS\Programs\RingInsiderFast -Recurse -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name FlightSettingsMaxPauseDays -Force -ErrorAction Ignore
}

<#
	.SYNOPSIS
	Repair Windows Update

	.EXAMPLE
	Repair-WindowsUpdate

	.NOTES
	Use it if Windows doesn't find updates or cannot install them

	.NOTES
	Removes the policies that turn Windows Update off, send it to a server of an organization, pin the feature update version or put updates off, and lifts the pause of updates

	.NOTES
	Turns the update services and scheduled tasks back on, lets the update programs start, and comments out the hosts file lines for the Windows Update servers

	.NOTES
	Clears the update cache: the update history in Settings gets empty, and the downloaded updates are downloaded again

	.NOTES
	Restores the component store with DISM if Windows has marked it as damaged. It may take a long time

	.NOTES
	Machine-wide
#>
function Repair-WindowsUpdate
{
	# Remove the policies that turn Windows Update off
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DisableWindowsUpdateAccess, DoNotConnectToWindowsUpdateInternetLocations, SetDisableUXWUAccess -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DisableWindowsUpdateAccess
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DoNotConnectToWindowsUpdateInternetLocations
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetDisableUXWUAccess
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name NoAutoUpdate -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name NoAutoUpdate
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoWindowsUpdate -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoWindowsUpdate
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoWindowsUpdate
	Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\WindowsUpdate, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\WindowsUpdate -Name DisableWindowsUpdateAccess -Force -ErrorAction Ignore
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\WindowsUpdate -Name DisableWindowsUpdateAccess
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\WindowsUpdate -Name DisableWindowsUpdateAccess

	# Remove the policies that send Windows Update to a server of an organization
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name WUServer, WUStatusServer, UpdateServiceUrlAlternate, SetPolicyDrivenUpdateSourceForFeatureUpdates, SetPolicyDrivenUpdateSourceForQualityUpdates, SetPolicyDrivenUpdateSourceForDriverUpdates, SetPolicyDrivenUpdateSourceForOtherUpdates -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name WUServer
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name WUStatusServer
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name UpdateServiceUrlAlternate
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetPolicyDrivenUpdateSourceForFeatureUpdates
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetPolicyDrivenUpdateSourceForQualityUpdates
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetPolicyDrivenUpdateSourceForDriverUpdates
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name SetPolicyDrivenUpdateSourceForOtherUpdates
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name UseWUServer, UseUpdateClassPolicySource -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name UseWUServer
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU -Name UseUpdateClassPolicySource

	# Remove the policies that pin the feature update version
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersion, TargetReleaseVersionInfo, ProductVersion -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersion
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name TargetReleaseVersionInfo
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name ProductVersion

	# Remove the policies that put updates off
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DeferFeatureUpdates, DeferFeatureUpdatesPeriodInDays, DeferQualityUpdates, DeferQualityUpdatesPeriodInDays, PauseFeatureUpdatesStartTime, PauseQualityUpdatesStartTime -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DeferFeatureUpdates
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DeferFeatureUpdatesPeriodInDays
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DeferQualityUpdates
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name DeferQualityUpdatesPeriodInDays
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name PauseFeatureUpdatesStartTime
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate -Name PauseQualityUpdatesStartTime

	# Lift the pause of updates, and remove the value that lets pause updates for years
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings -Name PauseUpdatesExpiryTime, PauseUpdatesStartTime, PauseFeatureUpdatesStartTime, PauseFeatureUpdatesEndTime, PauseQualityUpdatesStartTime, PauseQualityUpdatesEndTime, FlightSettingsMaxPauseDays -Force -ErrorAction Ignore

	# What Windows itself remembers about a pause set by a policy. Windows creates the status values anew
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UpdatePolicy\Settings -Name PausedFeatureStatus, PausedQualityStatus, PausedFeatureDate, PausedQualityDate -Force -ErrorAction Ignore

	# Set the disabled update services to their default startup types
	Get-Service -Name wuauserv, BITS, TrustedInstaller, InstallService, wlidsvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"} | Set-Service -StartupType Manual
	Get-Service -Name UsoSvc, CryptSvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"} | Set-Service -StartupType Automatic

	# Windows doesn't let change the startup type of these services through the service manager, so it is written to the registry
	if (Get-Service -Name DoSvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"})
	{
		New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Services\DoSvc -Name Start -PropertyType DWord -Value 2 -Force
	}
	if (Get-Service -Name mpssvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"})
	{
		New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Services\mpssvc -Name Start -PropertyType DWord -Value 2 -Force
	}
	if (Get-Service -Name WaaSMedicSvc -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"})
	{
		New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Services\WaaSMedicSvc -Name Start -PropertyType DWord -Value 3 -Force
	}
	if (Get-Service -Name msiserver -ErrorAction Ignore | Where-Object -FilterScript {$_.StartType -eq "Disabled"})
	{
		New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Services\msiserver -Name Start -PropertyType DWord -Value 3 -Force
	}

	# These services work all the time. Windows starts the others itself when they are needed
	Start-Service -Name CryptSvc, UsoSvc, DoSvc -ErrorAction Ignore

	# Turn the disabled scheduled tasks that look for updates and repair Windows Update back on
	Get-ScheduledTask -TaskPath "\Microsoft\Windows\UpdateOrchestrator\" -TaskName "Schedule Scan", "Schedule Scan Static Task", USO_UxBroker, "UUS Failover Task", "Report policies" -ErrorAction Ignore | Where-Object -FilterScript {$_.State -eq "Disabled"} | Enable-ScheduledTask
	Get-ScheduledTask -TaskPath "\Microsoft\Windows\WindowsUpdate\" -TaskName "Scheduled Start", "Refresh Group Policy Cache" -ErrorAction Ignore | Where-Object -FilterScript {$_.State -eq "Disabled"} | Enable-ScheduledTask
	Get-ScheduledTask -TaskPath "\Microsoft\Windows\InstallService\" -TaskName ScanForUpdates, ScanForUpdatesAsUser, SmartRetry -ErrorAction Ignore | Where-Object -FilterScript {$_.State -eq "Disabled"} | Enable-ScheduledTask

	# Let the programs of Windows Update and Windows Setup start: a debugger written for a program in the registry keeps it from starting
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\UsoClient.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\MoUsoCoreWorker.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\usocoreworker.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\wuauclt.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SIHClient.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\WaaSMedic.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\WaaSMedicAgent.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\MusNotification.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\MusNotificationUx.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\MusNotifyIcon.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\TiWorker.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\TrustedInstaller.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\upfc.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\InstallAgent.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\remsh.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\EOSNotify.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\UpdateAssistant.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\UpdateAssistantCheck.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\Windows10Upgrade.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\Windows10UpgraderApp.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\WindowsUpdateBox.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\SetupHost.exe" -Name Debugger -Force -ErrorAction Ignore
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Image File Execution Options\setupprep.exe" -Name Debugger -Force -ErrorAction Ignore

	# Comment out the hosts file lines that give an address to a Windows Update server. Any other line is left alone
	# The file is read and written byte for byte, so a comment in any encoding stays as it was
	$HostsFile = "$env:SystemRoot\System32\drivers\etc\hosts"
	if (Test-Path -Path $HostsFile)
	{
		$UpdateServers = "(^|\.)(windowsupdate\.com|update\.microsoft\.com|windowsupdate\.microsoft\.com|delivery\.mp\.microsoft\.com|do\.dsp\.mp\.microsoft\.com|emdl\.ws\.microsoft\.com|tsfe\.trafficshaping\.dsp\.mp\.microsoft\.com)$"
		$Encoding = [System.Text.Encoding]::GetEncoding("ISO-8859-1")
		$HostsContent = $Encoding.GetString([System.IO.File]::ReadAllBytes($HostsFile))
		$CleanedContent = ($HostsContent -split "`n" | ForEach-Object -Process {
			# A line is an address and the names it is given to. What stands after "#" is a comment
			if ((($_ -split "#")[0].Trim() -split "\s+" | Select-Object -Skip 1) -match $UpdateServers)
			{
				"# $_"
			}
			else
			{
				$_
			}
		}) -join "`n"
		if ($CleanedContent -cne $HostsContent)
		{
			# A tweaker can leave the file read-only
			$IsReadOnly = (Get-Item -Path $HostsFile -Force).IsReadOnly
			Set-ItemProperty -Path $HostsFile -Name IsReadOnly -Value $false
			[System.IO.File]::WriteAllBytes($HostsFile, $Encoding.GetBytes($CleanedContent))
			Set-ItemProperty -Path $HostsFile -Name IsReadOnly -Value $IsReadOnly
		}
	}

	# Clear the update cache: Windows creates the update database and downloads the updates anew
	# Windows starts its update services again when it likes, so they are stopped once more before another try
	$Attempt = 0
	do
	{
		$Attempt++

		# The Update Orchestrator Service starts the other services, and it doesn't stop while it looks for updates
		Stop-Service -Name UsoSvc -Force -NoWait -ErrorAction Ignore
		Stop-Service -Name DoSvc, BITS, wuauserv -Force -ErrorAction Ignore

		Remove-Item -Path $env:SystemRoot\SoftwareDistribution\Download, $env:SystemRoot\SoftwareDistribution\DataStore -Recurse -Force -ErrorAction Ignore
	}
	until (((Test-Path -Path $env:SystemRoot\SoftwareDistribution\Download, $env:SystemRoot\SoftwareDistribution\DataStore) -notcontains $true) -or ($Attempt -ge 3))

	Start-Service -Name CryptSvc, UsoSvc, DoSvc -ErrorAction Ignore

	# Restore the component store if Windows has marked it as damaged. DISM takes the files from Windows Update, and it may take a long time
	if ("$((Repair-WindowsImage -Online -CheckHealth).ImageHealthState)" -eq "Repairable")
	{
		& "$env:SystemRoot\System32\Dism.exe" /Online /Cleanup-Image /RestoreHealth
	}

	# Check for updates
	& "$env:SystemRoot\System32\UsoClient.exe" StartInteractiveScan
}

<#
	.SYNOPSIS
	Hibernation

	.PARAMETER Disable
	Disable hibernation

	.PARAMETER Enable
	Enable hibernation

	.EXAMPLE
	Hibernation -Enable

	.EXAMPLE
	Hibernation -Disable

	.NOTES
	Not recommended to turn off for laptops

	.NOTES
	Machine-wide
#>
function Hibernation
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			& "$env:SystemRoot\System32\powercfg.exe" /HIBERNATE OFF
		}
		"Enable"
		{
			& "$env:SystemRoot\System32\powercfg.exe" /HIBERNATE ON

			# powercfg fails if the firmware of the device does not support hibernation, and tells the reason itself
			if ($LASTEXITCODE -ne 0)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -Verbose
				Write-Error -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -ErrorAction SilentlyContinue
			}
		}
	}
}

<#
	.SYNOPSIS
	Power plan

	.PARAMETER High
	Set power plan to "High performance"

	.PARAMETER Balanced
	Set power plan to "Balanced"

	.EXAMPLE
	PowerPlan -High

	.EXAMPLE
	PowerPlan -Balanced

	.NOTES
	Not recommended to turn on for laptops

	.NOTES
	Machine-wide
#>
function PowerPlan
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "High"
		)]
		[switch]
		$High,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Balanced"
		)]
		[switch]
		$Balanced
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Power\PowerSettings -Name ActivePowerScheme -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Power\PowerSettings -Name ActivePowerScheme

	switch ($PSCmdlet.ParameterSetName)
	{
		"High"
		{
			& "$env:SystemRoot\System32\powercfg.exe" /SETACTIVE SCHEME_MIN
		}
		"Balanced"
		{
			& "$env:SystemRoot\System32\powercfg.exe" /SETACTIVE SCHEME_BALANCED
		}
	}
}

<#
	.SYNOPSIS
	Network adapters power management

	.PARAMETER Disable
	Do not allow the computer to turn off the active network adapters to save power

	.PARAMETER Enable
	Allow the computer to turn off the active network adapters to save power

	.EXAMPLE
	NetworkAdaptersSavePower -Disable

	.EXAMPLE
	NetworkAdaptersSavePower -Enable

	.NOTES
	Not recommended to turn off for laptops

	.NOTES
	Only physical network adapters that are currently connected are processed

	.NOTES
	Machine-wide
#>
function NetworkAdaptersSavePower
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Check whether adapters have AllowComputerToTurnOffDevice property to manage
	# All physical adapters are taken: the setting of an adapter that is not connected can be changed too
	$PhysicalAdapters = Get-NetAdapter -Physical
	$Adapters = $PhysicalAdapters | Get-NetAdapterPowerManagement -ErrorAction Ignore | Where-Object -FilterScript {$_.AllowComputerToTurnOffDevice -ne "Unsupported"}
	if (-not $Adapters)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.NoSupportedNetworkAdaptersFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.NoSupportedNetworkAdaptersFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	$AdapterNames = @($Adapters.Name)
	# Only the connected adapters lose a connection when they restart, so only they are waited for
	$ConnectedAdapterNames = @($PhysicalAdapters | Where-Object -FilterScript {($_.Name -in $AdapterNames) -and ($_.Status -eq "Up")} | ForEach-Object -Process {$_.Name})
	$SSID = $null
	$ProfileName = $null

	# Wi-Fi adapters whose power management will be changed
	# https://learn.microsoft.com/en-us/previous-versions/windows/desktop/legacy/hh968170(v=vs.85)
	$WiFiAdapters = @($PhysicalAdapters | Where-Object -FilterScript {($_.Name -in $ConnectedAdapterNames) -and ($_.NdisPhysicalMedium -eq 9)})

	# Check whether PC is currently connected to a Wi-Fi network
	if ($WiFiAdapters.Count -gt 0)
	{
		# Turn on desktop apps access to location
		# "netsh wlan" requires location permission to get the connected Wi-Fi network SSID
		New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location -Name Value -PropertyType String -Value Allow -Force
		New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location -Name Value -PropertyType String -Value Allow -Force
		if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location\NonPackaged))
		{
			New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location\NonPackaged -Force
		}
		New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\CapabilityAccessManager\ConsentStore\location\NonPackaged -Name Value -PropertyType String -Value Allow -Force

		# Remove all policies in order to make changes visible in UI
		Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors -Name DisableLocation -Force -ErrorAction Ignore
		Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\AppPrivacy -Name LetAppsAccessLocation -Force -ErrorAction Ignore
		Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\LocationAndSensors -Name DisableLocation
		Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\AppPrivacy -Name LetAppsAccessLocation

		# Get currently connected Wi-Fi network SSID
		# Get the whole output first: Select-Object -First 1 in the same pipeline would terminate netsh
		$WLAN = & "$env:SystemRoot\System32\netsh.exe" wlan show interfaces
		$WLAN = $WLAN | Where-Object -FilterScript {$_.Trim().StartsWith("SSID")} | Select-Object -First 1

		if (-not $WLAN)
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.LocationServicesDisabled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
			Write-Error -Message ($Localization.LocationServicesDisabled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

			Start-Process -FilePath ms-settings:privacy-location

			return
		}

		$SSID = $WLAN.Split(":", 2)[1].Trim()

		# Get the WLAN profile name by SSID, since they may differ
		$WLANProfile = Get-ChildItem -Path "$env:ProgramData\Microsoft\Wlansvc\Profiles\Interfaces" -Filter *.xml -Recurse -ErrorAction Ignore | ForEach-Object -Process {
			([xml](Get-Content -Path $_.FullName -Raw -Encoding utf8)).WLANProfile
		} | Where-Object -FilterScript {$_.SSIDConfig.SSID.name -eq $SSID} | Select-Object -First 1

		if ($WLANProfile)
		{
			$ProfileName = $WLANProfile.name
		}
		else
		{
			# Profile was not found
			$ProfileName = $SSID
		}
	}

	# Check whether PC has Internet access before adapters restart
	# If not (no Internet or NCSI active probing is disabled), we will wait only until adapters are up
	$HadInternet = [bool](Get-NetConnectionProfile -ErrorAction Ignore | Where-Object -FilterScript {($_.IPv4Connectivity -eq "Internet") -or ($_.IPv6Connectivity -eq "Internet")})

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			foreach ($Adapter in $Adapters)
			{
				$Adapter.AllowComputerToTurnOffDevice = "Disabled"
				$Adapter | Set-NetAdapterPowerManagement
			}
		}
		"Enable"
		{
			foreach ($Adapter in $Adapters)
			{
				$Adapter.AllowComputerToTurnOffDevice = "Enabled"
				$Adapter | Set-NetAdapterPowerManagement
			}
		}
	}

	# Nothing was connected, so there is no connection to wait for
	if ($ConnectedAdapterNames.Count -eq 0)
	{
		return
	}

	Write-Information -MessageData "" -InformationAction Continue
	# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
	Write-Verbose -Message ([WinAPI.GetStrings]::GetString(12612)) -Verbose

	# Adapters restart asynchronously, and they stay "Up" for a few seconds after Set-NetAdapterPowerManagement
	# Wait until at least one adapter goes down, otherwise the check below would pass before the restart
	# Some drivers don't restart the adapter at all, so wait 10 seconds at most
	$Timer = [System.Diagnostics.Stopwatch]::StartNew()
	do
	{
		Start-Sleep -Milliseconds 500

		# An adapter may disappear while its driver is reloading, so count only adapters that are up
		$UpAdapters = @(Get-NetAdapter -Physical -Name $ConnectedAdapterNames -ErrorAction Ignore | Where-Object -FilterScript {$_.Status -eq "Up"})
	}
	while (($UpAdapters.Count -eq $ConnectedAdapterNames.Count) -and ($Timer.Elapsed.TotalSeconds -lt 10))

	# Wait until Internet access is restored, or until adapters are up if there was no Internet access before. 60 seconds at most
	# Otherwise functions below will indicate that there is no Internet connection
	$Timer.Restart()
	$Attempt = 0
	while ($Timer.Elapsed.TotalSeconds -lt 60)
	{
		if ($HadInternet)
		{
			$IsReady = [bool](Get-NetConnectionProfile -ErrorAction Ignore | Where-Object -FilterScript {($_.IPv4Connectivity -eq "Internet") -or ($_.IPv6Connectivity -eq "Internet")})
		}
		else
		{
			$UpAdapters = @(Get-NetAdapter -Physical -Name $ConnectedAdapterNames -ErrorAction Ignore | Where-Object -FilterScript {$_.Status -eq "Up"})
			$IsReady = $UpAdapters.Count -eq $ConnectedAdapterNames.Count
		}

		if ($IsReady)
		{
			break
		}

		# If Wi-Fi network was used and Wi-Fi adapter is not connected yet, connect to it again
		# Retry every 10 seconds in case the adapter was not ready
		if ($SSID -and ($Attempt % 5 -eq 0))
		{
			$WiFiConnected = Get-NetAdapter -Physical -Name $WiFiAdapters.Name -ErrorAction Ignore | Where-Object -FilterScript {$_.Status -eq "Up"}
			if (-not $WiFiConnected)
			{
				# Connect to Wi-Fi
				$Parameters = @{
					FilePath     = "$env:SystemRoot\System32\netsh.exe"
					ArgumentList = "wlan connect name=`"$ProfileName`" ssid=`"$SSID`""
					WindowStyle  = "Hidden"
					Wait         = $true
				}
				Start-Process @Parameters
			}
		}

		Start-Sleep -Seconds 2
		$Attempt++
	}
}

<#
	.SYNOPSIS
	Override for default input method

	.PARAMETER English
	Override for default input method: English (United States)

	.PARAMETER Default
	Override for default input method: use language list

	.EXAMPLE
	InputMethod -English

	.EXAMPLE
	InputMethod -Default

	.NOTES
	Current user
#>
function InputMethod
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "English"
		)]
		[switch]
		$English,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"English"
		{
			Set-WinDefaultInputMethodOverride -InputTip "0409:00000409"
		}
		"Default"
		{
			Remove-ItemProperty -Path "HKCU:\Control Panel\International\User Profile" -Name InputMethodOverride -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	A different input method for each app window

	.PARAMETER Enable
	Let me use a different input method for each app window

	.PARAMETER Disable
	Do not use a different input method for each app window

	.EXAMPLE
	AppsLanguageSwitch -Enable

	.EXAMPLE
	AppsLanguageSwitch -Disable

	.NOTES
	Current user
#>
function AppsLanguageSwitch
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			Set-WinLanguageBarOption -UseLegacySwitchMode
		}
		"Disable"
		{
			Set-WinLanguageBarOption
		}
	}
}

<#
	.SYNOPSIS
	Change the location of user folders

	.PARAMETER Root
	Change the location of user folders to the root of any drive using an interactive menu

	.PARAMETER Custom
	Select the location of user folders manually using a folder browser dialog

	.PARAMETER Default
	Change the location of user folders to the default values

	.EXAMPLE
	Set-UserShellFolderLocation -Root

	.EXAMPLE
	Set-UserShellFolderLocation -Custom

	.EXAMPLE
	Set-UserShellFolderLocation -Default

	.NOTES
	User files and folders won't be moved to the new location

	.NOTES
	Current user
#>
function Set-UserShellFolderLocation
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Root"
		)]
		[switch]
		$Root,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Custom"
		)]
		[switch]
		$Custom,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	# Localized user folder name IDs for "WinAPI.GetStrings" function
	$LocalizedUserFolderNameIDs = @{
		"Desktop"   = "21769"
		"Documents" = "21770"
		"Downloads" = "21798"
		"Music"     = "21790"
		"Pictures"  = "21779"
		"Videos"    = "21791"
	}

	# Registry user folder names
	$Global:UserFolderRegistry = @{
		"Desktop"   = "Desktop"
		"Documents" = "Personal"
		"Downloads" = "{374DE290-123F-4565-9164-39C4925E467B}"
		"Music"     = "My Music"
		"Pictures"  = "My Pictures"
		"Videos"    = "My Video"
	}

	$Global:UserFolderGUIDs = @{
		"Desktop"   = "{754AC886-DF64-4CBA-86B5-F7FBF4FBCEF5}"
		"Documents" = "{F42EE2D3-909F-4907-8871-4C22FC0BF756}"
		"Downloads" = "{7d83ee9b-2244-4e70-b1f5-5393042af1e4}"
		"Music"     = "{A0C69A99-21C8-4671-8703-7934162FCF1D}"
		"Pictures"  = "{0DDD015D-B06C-45D5-8C4C-F59713854639}"
		"Videos"    = "{35286A68-3C57-41A1-BBB1-0EAE73D76C95}"
	}

	# Contents of the hidden desktop.ini file for each type of user folders
	# Empty string at the beginning
	$Desktop = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21769
IconResource=%SystemRoot%\System32\imageres.dll,-183
"@

	# Empty string at the beginning
	$Documents = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21770
IconResource=%SystemRoot%\System32\imageres.dll,-112
IconFile=%SystemRoot%\System32\shell32.dll
IconIndex=-235
"@

	# Empty string at the beginning
	$Downloads = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21798
IconResource=%SystemRoot%\System32\imageres.dll,-184
"@

	# Empty string at the beginning
	$Music = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21790
InfoTip=@%SystemRoot%\system32\shell32.dll,-12689
IconResource=%SystemRoot%\System32\imageres.dll,-108
IconFile=%SystemRoot%\System32\shell32.dll
IconIndex=-237
"@

	# Empty string at the beginning
	$Pictures = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21779
InfoTip=@%SystemRoot%\system32\shell32.dll,-12688
IconResource=%SystemRoot%\System32\imageres.dll,-113
IconFile=%SystemRoot%\System32\shell32.dll
IconIndex=-236
"@

	# Empty string at the beginning
	$Videos = @"

[.ShellClassInfo]
LocalizedResourceName=@%SystemRoot%\system32\shell32.dll,-21791
InfoTip=@%SystemRoot%\system32\shell32.dll,-12690
IconResource=%SystemRoot%\System32\imageres.dll,-189
IconFile=%SystemRoot%\System32\shell32.dll
IconIndex=-238
"@

	$Global:DesktopINI = @{
		"Desktop"   = $Desktop
		"Documents" = $Documents
		"Downloads" = $Downloads
		"Music"     = $Music
		"Pictures"  = $Pictures
		"Videos"    = $Videos
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Root"
		{
			# Store all fixed disks' letters except the system drive to call with Show-Menu function
			# https://learn.microsoft.com/en-us/dotnet/api/system.io.drivetype
			$DriveLetters = @((Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_LogicalDisk | Where-Object -FilterScript {($_.DriveType -eq 3) -and ($_.Name -ne $env:SystemDrive)}).DeviceID | Sort-Object)
			if (-not $DriveLetters)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.OnlyOneDriveFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.OnlyOneDriveFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			foreach ($UserFolder in @("Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos"))
			{
				# Extract localized user folders strings from %SystemRoot%\System32\shell32.dll
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.DriveSelect -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose

				$CurrentUserFolderLocation = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name $UserFolderRegistry[$UserFolder]
				Write-Verbose -Message ($Localization.CurrentUserFolderLocation -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder]), $CurrentUserFolderLocation) -Verbose
				Write-Warning -Message $Localization.FilesWontBeMoved

				do
				{
					$Choice = Show-Menu -Menu $DriveLetters -Default $DriveLetters.Count -AddSkip

					switch ($Choice)
					{
						{$DriveLetters -contains $Choice}
						{
							Set-UserShellFolder -UserFolder $UserFolder -Path "$($Choice)\$UserFolder"
						}
						$Skip
						{
							Write-Information -MessageData "" -InformationAction Continue
							Write-Verbose -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose
							Write-Error -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -ErrorAction SilentlyContinue
						}
						$KeyboardArrows {}
					}
				}
				until ($Choice -ne $KeyboardArrows)
			}
		}
		"Custom"
		{
			foreach ($UserFolder in @("Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos"))
			{
				# Extract localized user folders strings from %SystemRoot%\System32\shell32.dll
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.UserFolderRequest -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose

				$CurrentUserFolderLocation = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name $UserFolderRegistry[$UserFolder]
				Write-Verbose -Message ($Localization.CurrentUserFolderLocation -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder]), $CurrentUserFolderLocation) -Verbose
				Write-Warning -Message $Localization.FilesWontBeMoved

				do
				{
					$Choice = Show-Menu -Menu $Browse -Default 1 -AddSkip

					switch ($Choice)
					{
						$Browse
						{
							Add-Type -AssemblyName System.Windows.Forms
							$FolderBrowserDialog = New-Object -TypeName System.Windows.Forms.FolderBrowserDialog
							$FolderBrowserDialog.Description = $Localization.FolderSelect
							$FolderBrowserDialog.RootFolder = "MyComputer"

							# Force move the open file dialog to the foreground
							$Focus = New-Object -TypeName System.Windows.Forms.Form -Property @{TopMost = $true}
							[void]$FolderBrowserDialog.ShowDialog($Focus)

							if ($FolderBrowserDialog.SelectedPath)
							{
								if ($FolderBrowserDialog.SelectedPath -eq "$env:SystemDrive\")
								{
									Write-Information -MessageData "" -InformationAction Continue
									Write-Verbose -Message $Localization.UserFolderLocationMove -Verbose

									# Show the menu again
									$Choice = $KeyboardArrows
								}
								else
								{
									Set-UserShellFolder -UserFolder $UserFolder -Path $FolderBrowserDialog.SelectedPath
								}
							}
						}
						$Skip
						{
							Write-Information -MessageData "" -InformationAction Continue
							Write-Verbose -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose
							Write-Error -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -ErrorAction SilentlyContinue
						}
						$KeyboardArrows {}
					}
				}
				until ($Choice -ne $KeyboardArrows)
			}
		}
		"Default"
		{
			foreach ($UserFolder in @("Desktop", "Documents", "Downloads", "Music", "Pictures", "Videos"))
			{
				# Extract localized user folders strings from %SystemRoot%\System32\shell32.dll
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.UserDefaultFolder -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose

				$CurrentUserFolderLocation = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name $UserFolderRegistry[$UserFolder]
				Write-Verbose -Message ($Localization.CurrentUserFolderLocation -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder]), $CurrentUserFolderLocation) -Verbose
				Write-Warning -Message $Localization.FilesWontBeMoved

				do
				{
					$Choice = Show-Menu -Menu $Yes -Default 1 -AddSkip

					switch ($Choice)
					{
						$Yes
						{
							Set-UserShellFolder -UserFolder $UserFolder -Path "$env:USERPROFILE\$UserFolder"
						}
						$Skip
						{
							Write-Information -MessageData "" -InformationAction Continue
							Write-Verbose -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -Verbose
							Write-Error -Message ($Localization.UserFolderMoveSkipped -f [WinAPI.GetStrings]::GetString($LocalizedUserFolderNameIDs[$UserFolder])) -ErrorAction SilentlyContinue
						}
						$KeyboardArrows {}
					}
				}
				until ($Choice -ne $KeyboardArrows)
			}
		}
	}
}

<#
	.SYNOPSIS
	The location to save screenshots when pressing Windows+PrtScr or using Windows+Shift+S

	.PARAMETER Desktop
	Save screenshots on the Desktop when pressing Windows+PrtScr or using Windows+Shift+S

	.PARAMETER Default
	Save screenshots in the Pictures folder when pressing Windows+PrtScr or using Windows+Shift+S

	.EXAMPLE
	WinPrtScrFolder -Desktop

	.EXAMPLE
	WinPrtScrFolder -Default

	.NOTES
	Current user
#>
function WinPrtScrFolder
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Desktop"
		)]
		[switch]
		$Desktop,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	# Check whether user is logged into OneDrive (Microsoft account)
	$UserEmailPersonal = Get-ItemProperty -Path HKCU:\Software\Microsoft\OneDrive\Accounts\Personal -Name UserEmail -ErrorAction Ignore
	$UserEmailBusiness = Get-ItemProperty -Path HKCU:\Software\Microsoft\OneDrive\Accounts\Business1 -Name UserEmail -ErrorAction Ignore
	if ($UserEmailPersonal -or $UserEmailBusiness)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.OneDriveAccountUsageFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.OneDriveAccountUsageFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Desktop"
		{
			$DesktopFolder = Get-ItemPropertyValue -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name Desktop
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{B7BEDE81-DF94-4682-A7D8-57A52620B86F}" -PropertyType ExpandString -Value $DesktopFolder -Force
		}
		"Default"
		{
			Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\User Shell Folders" -Name "{B7BEDE81-DF94-4682-A7D8-57A52620B86F}" -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The Print screen key usage

	.PARAMETER Enable
	Use the Print screen key to open screen snipping

	.PARAMETER Disable
	Do not use the Print screen key to open screen snipping

	.EXAMPLE
	PrtScnSnippingTool -Enable

	.EXAMPLE
	PrtScnSnippingTool -Disable

	.NOTES
	Current user
#>
function PrtScnSnippingTool
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Keyboard" -Name PrintScreenKeyForSnippingEnabled -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Keyboard" -Name PrintScreenKeyForSnippingEnabled -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Reserved storage

	.PARAMETER Disable
	Disable and delete reserved storage after the next update installation

	.PARAMETER Enable
	Enable reserved storage after the next update installation

	.EXAMPLE
	ReservedStorage -Disable

	.EXAMPLE
	ReservedStorage -Enable

	.NOTES
	Machine-wide
#>
function ReservedStorage
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			try
			{
				Set-WindowsReservedStorageState -State Disabled -ErrorAction Stop
			}
			catch
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.ReservedStorageIsInUse, ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.ReservedStorageIsInUse, ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue
			}
		}
		"Enable"
		{
			Set-WindowsReservedStorageState -State Enabled
		}
	}
}

<#
	.SYNOPSIS
	Help lookup via F1

	.PARAMETER Disable
	Disable help lookup via F1

	.PARAMETER Enable
	Enable help lookup via F1

	.EXAMPLE
	F1HelpPage -Disable

	.EXAMPLE
	F1HelpPage -Enable

	.NOTES
	Current user
#>
function F1HelpPage
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			if (-not (Test-Path -Path "HKCU:\Software\Classes\Typelib\{8cec5860-07a1-11d9-b15e-000d56bfe6ee}\1.0\0\win64"))
			{
				New-Item -Path "HKCU:\Software\Classes\Typelib\{8cec5860-07a1-11d9-b15e-000d56bfe6ee}\1.0\0\win64" -Force
			}
			New-ItemProperty -Path "HKCU:\Software\Classes\Typelib\{8cec5860-07a1-11d9-b15e-000d56bfe6ee}\1.0\0\win64" -Name "(default)" -PropertyType String -Value "" -Force
		}
		"Enable"
		{
			Remove-Item -Path "HKCU:\Software\Classes\Typelib\{8cec5860-07a1-11d9-b15e-000d56bfe6ee}" -Recurse -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Num Lock at startup

	.PARAMETER Enable
	Enable Num Lock at startup

	.PARAMETER Disable
	Disable Num Lock at startup

	.EXAMPLE
	NumLock -Enable

	.EXAMPLE
	NumLock -Disable

	.NOTES
	Machine-wide
#>
function NumLock
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path "Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard" -Name InitialKeyboardIndicators -PropertyType String -Value 2147483650 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path "Registry::HKEY_USERS\.DEFAULT\Control Panel\Keyboard" -Name InitialKeyboardIndicators -PropertyType String -Value 2147483648 -Force
		}
	}
}

<#
	.SYNOPSIS
	Caps Lock

	.PARAMETER Disable
	Disable Caps Lock

	.PARAMETER Enable
	Enable Caps Lock

	.EXAMPLE
	CapsLock -Disable

	.EXAMPLE
	CapsLock -Enable

	.NOTES
	Machine-wide
#>
function CapsLock
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	Remove-ItemProperty -Path "HKCU:\Keyboard Layout" -Name Attributes -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout" -Name "Scancode Map" -PropertyType Binary -Value ([byte[]](0,0,0,0,0,0,0,0,2,0,0,0,0,0,58,0,0,0,0,0)) -Force
		}
		"Enable"
		{
			Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Keyboard Layout" -Name "Scancode Map" -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The shortcut to start Sticky Keys

	.PARAMETER Disable
	Turn off Sticky keys when pressing the Shift key 5 times

	.PARAMETER Enable
	Turn on Sticky keys when pressing the Shift key 5 times

	.EXAMPLE
	StickyShift -Disable

	.EXAMPLE
	StickyShift -Enable

	.NOTES
	Current user
#>
function StickyShift
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Only the bit of the shortcut (4) is changed: the other bits are Sticky Keys itself and its options
	# A clean Windows has 510, which is taken when the value is missing or is not a number
	$Flags = 0
	if (-not [int]::TryParse([Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Control Panel\Accessibility\StickyKeys", "Flags", $null), [ref]$Flags))
	{
		$Flags = 510
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Accessibility\StickyKeys" -Name Flags -PropertyType String -Value ($Flags -band -bnot 4) -Force
		}
		"Enable"
		{
			New-ItemProperty -Path "HKCU:\Control Panel\Accessibility\StickyKeys" -Name Flags -PropertyType String -Value ($Flags -bor 4) -Force
		}
	}
}

<#
	.SYNOPSIS
	AutoPlay for all media and devices

	.PARAMETER Disable
	Don't use AutoPlay for all media and devices

	.PARAMETER Enable
	Use AutoPlay for all media and devices

	.EXAMPLE
	Autoplay -Disable

	.EXAMPLE
	Autoplay -Enable

	.NOTES
	Current user
#>
function Autoplay
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer, HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoDriveTypeAutoRun -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoDriveTypeAutoRun
	Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Explorer -Name NoDriveTypeAutoRun

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers -Name DisableAutoplay -PropertyType DWord -Value 1 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\AutoplayHandlers -Name DisableAutoplay -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Thumbnail cache removal

	.PARAMETER Disable
	Disable thumbnail cache removal

	.PARAMETER Enable
	Enable thumbnail cache removal

	.EXAMPLE
	ThumbnailCacheRemoval -Disable

	.EXAMPLE
	ThumbnailCacheRemoval -Enable

	.NOTES
	Machine-wide
#>
function ThumbnailCacheRemoval
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Thumbnail Cache" -Name Autorun -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Thumbnail Cache" -Name Autorun -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Thumbnail Cache" -Name Autorun -PropertyType DWord -Value 3 -Force
			New-ItemProperty -Path "HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\Thumbnail Cache" -Name Autorun -PropertyType DWord -Value 3 -Force
		}
	}
}

<#
	.SYNOPSIS
	Restart apps after signing in

	.PARAMETER Enable
	Automatically save my restartable apps and restart them when I sign back in

	.PARAMETER Disable
	Turn off automatically saving my restartable apps and restarting them when I sign back in

	.EXAMPLE
	SaveRestartableApps -Enable

	.EXAMPLE
	SaveRestartableApps -Disable

	.NOTES
	Current user
#>
function SaveRestartableApps
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name RestartApps -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Winlogon" -Name RestartApps -PropertyType DWord -Value 0 -Force
		}
	}
}

<#
	.SYNOPSIS
	Restore previous folder windows at logon

	.PARAMETER Disable
	Do not restore previous folder windows at logon

	.PARAMETER Enable
	Restore previous folder windows at logon

	.EXAMPLE
	RestorePreviousFolders -Disable

	.EXAMPLE
	RestorePreviousFolders -Enable

	.NOTES
	Current user
#>
function RestorePreviousFolders
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name PersistBrowsers -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced -Name PersistBrowsers -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Register an app, calculate the hash, and associate it with an extension with the "How do you want to open this" pop-up hidden

	.PARAMETER ProgramPath
	Path to a program to associate an extension with or its ProgId

	.PARAMETER Extension
	Extension type

	.PARAMETER Icon
	Path to an icon

	.EXAMPLE
	Set-Association -ProgramPath 'C:\SumatraPDF.exe' -Extension .pdf -Icon '%SystemRoot%\System32\shell32.dll,100'

	.EXAMPLE
	Set-Association -ProgramPath '%ProgramFiles%\Notepad++\notepad++.exe' -Extension .txt -Icon '%ProgramFiles%\Notepad++\notepad++.exe,0'

	.EXAMPLE
	Set-Association -ProgramPath MSEdgeHTM -Extension .html

	.NOTES
	Machine-wide
#>
function Set-Association
{
	[CmdletBinding()]
	Param
	(
		[Parameter(
			Mandatory = $true
		)]
		[string]
		$ProgramPath,

		[Parameter(
			Mandatory = $true
		)]
		[string]
		$Extension,

		[Parameter(
			Mandatory = $false
		)]
		[string]
		$Icon
	)

	# Function call string with actual parameter values
	# $MyInvocation.Line contains unexpanded variables if the function is called from another function, e.g. Import-Associations
	$Arguments = foreach ($Parameter in $PSBoundParameters.GetEnumerator())
	{
		if ($Parameter.Value)
		{
			"-{0} '{1}'" -f $Parameter.Key, $Parameter.Value.Replace("'", "''")
		}
	}
	$FunctionCall = (@($MyInvocation.MyCommand.Name) + @($Arguments)) -join " "

	$ProgramPath = [System.Environment]::ExpandEnvironmentVariables($ProgramPath)
	# The whole command to save to shell\open\command if $ProgramPath contains arguments
	$OpenCommand = $null

	# If $ProgramPath is a path to an executable
	if ($ProgramPath.Contains(":"))
	{
		$ExeIndex = $ProgramPath.IndexOf(".exe", [System.StringComparison]::OrdinalIgnoreCase)
		if ($ExeIndex -ge 0)
		{
			# Export-Associations saves the whole command, e.g. "C:\Program Files\App\app.exe" --open "%1"
			# Keep it to save its arguments, and cut $ProgramPath to the path to the executable
			# A command gets the file as %1, %L or %*
			if ($ProgramPath.Substring($ExeIndex + 4) -match "%[1L*]")
			{
				$OpenCommand = $ProgramPath
			}

			$ProgramPath = $ProgramPath.Substring(0, $ExeIndex + 4).Trim().Trim('"')
		}

		if (-not (Test-Path -Path $ProgramPath))
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.ProgramPathNotExists -f $ProgramPath), ($Localization.RestartFunction -f $FunctionCall) -join " ") -Verbose
			Write-Error -Message (($Localization.ProgramPathNotExists -f $ProgramPath), ($Localization.RestartFunction -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue

			return
		}
	}
	else
	{
		# ProgId is not registered
		if (-not (Test-Path -Path "Registry::HKEY_CLASSES_ROOT\$ProgramPath"))
		{
			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message (($Localization.ProgIdNotExists -f $ProgramPath), ($Localization.RestartFunction -f $FunctionCall) -join " ") -Verbose
			Write-Error -Message (($Localization.ProgIdNotExists -f $ProgramPath), ($Localization.RestartFunction -f $FunctionCall) -join " ") -ErrorAction SilentlyContinue

			return
		}
	}

	if (Test-Path -Path $ProgramPath)
	{
		# Generate ProgId
		$ProgId = (Get-Item -Path $ProgramPath).BaseName + $Extension.ToUpperInvariant()
	}
	else
	{
		$ProgId = $ProgramPath
	}

	$OrigProgID = [Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Classes\$Extension", "", $null)

	[array]$RegisteredProgIDs = @()

	# Microsoft has blocked write access to UserChoice key for .pdf extension and http/https protocols with KB5034765 release, so we have to write values with a copy of powershell.exe to bypass UCPD driver restrictions
	# UCPD driver tracks all executables to block the access to the registry so all registry records will be made within powershell_temp.exe in this function just in case
	Copy-Item -Path "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -Destination "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -Force

	# Register %1 argument if ProgId exists as an executable file
	try
	{
		if (Test-Path -Path $ProgramPath)
		{
			if (-not (Test-Path -Path "HKCU:\Software\Classes\$ProgId\shell\open\command"))
			{
				New-Item -Path "HKCU:\Software\Classes\$ProgId\shell\open\command" -Force
			}

			if (-not $OpenCommand)
			{
				$OpenCommand = "`"$ProgramPath`" `"%1`""
			}
			New-ItemProperty -Path "HKCU:\Software\Classes\$ProgId\shell\open\command" -Name "(Default)" -PropertyType String -Value $OpenCommand -Force

			$FileNameEXE = Split-Path -Path $ProgramPath -Leaf
			if (-not (Test-Path -Path "HKCU:\Software\Classes\Applications\$FileNameEXE\shell\open\command"))
			{
				New-Item -Path "HKCU:\Software\Classes\Applications\$FileNameEXE\shell\open\command" -Force
			}
			New-ItemProperty -Path "HKCU:\Software\Classes\Applications\$FileNameEXE\shell\open\command" -Name "(Default)" -PropertyType String -Value $OpenCommand -Force
		}

		if ($Icon)
		{
			$Icon = [System.Environment]::ExpandEnvironmentVariables($Icon)

			if (-not (Test-Path -Path "HKCU:\Software\Classes\$ProgId\DefaultIcon"))
			{
				New-Item -Path "HKCU:\Software\Classes\$ProgId\DefaultIcon" -Force
			}
			New-ItemProperty -Path "HKCU:\Software\Classes\$ProgId\DefaultIcon" -Name "(default)" -PropertyType String -Value $Icon -Force
		}

		New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\ApplicationAssociationToasts -Name "$($ProgID)_$($Extension)" -PropertyType DWord -Value 0 -Force

		if ($Extension.Contains("."))
		{
			[string]$Associations = "FileAssociations"

			# If file extension specified, configure extension
			Write-ExtensionKeys -ProgId $ProgId -Extension $Extension

			# Save ProgIds history with extension for the system ProgId
			if ($OrigProgID)
			{
				$RegisteredProgIDs += $OrigProgID
			}
		}
		else
		{
			[string]$Associations = "UrlAssociations"

			$SubKey = "Software\Microsoft\Windows\Shell\Associations\UrlAssociations\$Extension\UserChoice"

			# Write the UserChoice key with its hash
			Write-UserChoice -SubKey $SubKey -ProgId $ProgId -Extension $Extension
		}

		# If there is a ProgId extension, overwrite it to the configured value by default
		if ($OrigProgID)
		{
			if (-not (Test-Path -Path Registry::HKEY_USERS\.DEFAULT\Software\Microsoft\Windows\CurrentVersion\FileAssociations\ProgIds))
			{
				New-Item -Path Registry::HKEY_USERS\.DEFAULT\Software\Microsoft\Windows\CurrentVersion\FileAssociations\ProgIds -Force
			}
			New-ItemProperty -Path Registry::HKEY_USERS\.DEFAULT\Software\Microsoft\Windows\CurrentVersion\FileAssociations\ProgIds -Name "_$($Extension)" -PropertyType DWord -Value 1 -Force
		}

		# Setting 'NoOpenWith' for all registered UWP ProgIds of the extension
		$OpenWithProgids = Get-Item -Path "Registry::HKEY_CLASSES_ROOT\$Extension\OpenWithProgids" -ErrorAction Ignore
		if ($OpenWithProgids)
		{
			foreach ($AppxProgID in @($OpenWithProgids.Property | Where-Object -FilterScript {$_ -match "AppX"}))
			{
				# If an app is installed
				if ([Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Classes\$AppxProgID\Shell\open", "PackageId", $null))
				{
					# If the specified ProgId is equal to UWP installed ProgId
					if ($ProgId -eq $AppxProgID)
					{
						# Remove association limitations for this UWP app
						Remove-ItemProperty -Path "HKCU:\Software\Classes\$AppxProgID" -Name NoOpenWith, NoStaticDefaultVerb -Force -ErrorAction Ignore
					}
					else
					{
						New-ItemProperty -Path "HKCU:\Software\Classes\$AppxProgID" -Name NoOpenWith -PropertyType String -Value "" -Force
					}

					$RegisteredProgIDs += $AppxProgID
				}
			}
		}

		# Paint (PBrush) is a registered handler for every "picture" kind extension
		if ([Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\KindMap", $Extension, $null) -eq "picture")
		{
			if ([Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SOFTWARE\Classes\PBrush\CLSID", "", $null))
			{
				$RegisteredProgIDs += "PBrush"
			}
		}

		# ProgIds of registered applications for the extension or protocol, machine-wide and per-user
		foreach ($Hive in @("HKEY_LOCAL_MACHINE", "HKEY_CURRENT_USER"))
		{
			$RegisteredApplications = Get-ItemProperty -Path "Registry::$Hive\Software\RegisteredApplications" -ErrorAction Ignore
			if (-not $RegisteredApplications)
			{
				continue
			}

			foreach ($Item in @((Get-Item -Path "Registry::$Hive\Software\RegisteredApplications").Property))
			{
				# Not $SubKey: PowerShell variable names are case-insensitive, so it would overwrite the UserChoice subkey above
				$ApplicationSubKey = $RegisteredApplications.$Item
				if ($ApplicationSubKey)
				{
					$isProgID = [Microsoft.Win32.Registry]::GetValue("$Hive\$ApplicationSubKey\$Associations", $Extension, $null)
					if ($isProgID)
					{
						$RegisteredProgIDs += $isProgID
					}
				}
			}
		}

		foreach ($UserProgID in @($RegisteredProgIDs | Sort-Object -Unique))
		{
			New-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\ApplicationAssociationToasts" -Name "$($UserProgID)_$($Extension)" -PropertyType DWord -Value 0 -Force
		}
	}
	finally
	{
		Remove-Item -Path "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell_temp.exe" -Force -ErrorAction Ignore
	}
}

<#
	.SYNOPSIS
	Export all Windows associations

	.EXAMPLE
	Export-Associations

	.NOTES
	Associations will be exported as the Application_Associations.json file in the script root folder

	.NOTES
	You need to install all the apps listed in the exported JSON file to restore all associations

	.NOTES
	Machine-wide
#>
function Export-Associations
{
	& "$env:SystemRoot\System32\Dism.exe" /Online /Export-DefaultAppAssociations:"$env:TEMP\Application_Associations.xml"

	# ProgIds registered by packaged (UWP) apps
	$AppxProgIds = @((Get-ChildItem -Path "Registry::HKEY_CLASSES_ROOT\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\PackageRepository\Extensions\ProgIDs").PSChildName)

	[xml]$XML = Get-Content -Path "$env:TEMP\Application_Associations.xml" -Encoding utf8 -Raw

	$ClassesRoots = @(
		"HKEY_CURRENT_USER\Software\Classes",
		"HKEY_LOCAL_MACHINE\SOFTWARE\Classes"
	)

	$AllJSON = foreach ($Association in $XML.DefaultAssociations.Association)
	{
		# Reset values on every iteration not to inherit them from the previous association
		$ProgramPath = ""
		$Program     = ""
		$Icon        = ""

		# UWP apps are resolved by ProgId only: no program path or icon needed
		if ($AppxProgIds -notcontains $Association.ProgId)
		{
			# Program path
			foreach ($ClassesRoot in $ClassesRoots)
			{
				$Command = [string][Microsoft.Win32.Registry]::GetValue("$ClassesRoot\$($Association.ProgId)\shell\open\command", "", $null)
				if (-not $Command)
				{
					continue
				}

				$Command = $Command.Trim()
				$ExeIndex = $Command.IndexOf(".exe", [System.StringComparison]::OrdinalIgnoreCase)
				if ($ExeIndex -lt 0)
				{
					continue
				}

				$Executable = $Command.Substring(0, $ExeIndex + 4).Trim().Trim('"')
				if ($Executable -and (Test-Path -LiteralPath ([System.Environment]::ExpandEnvironmentVariables($Executable))))
				{
					$ProgramPath = $Command
					$Program     = $Executable
					break
				}
			}

			# Icon
			foreach ($ClassesRoot in $ClassesRoots)
			{
				$DefaultIcon = [string][Microsoft.Win32.Registry]::GetValue("$ClassesRoot\$($Association.ProgId)\DefaultIcon", "", $null)
				if (-not $DefaultIcon)
				{
					continue
				}

				$DefaultIcon = $DefaultIcon.Trim()
				$IconPath    = $DefaultIcon

				# "path,index" -> "path"
				if ((-not $DefaultIcon.EndsWith(".ico", [System.StringComparison]::OrdinalIgnoreCase)) -and $DefaultIcon.Contains(","))
				{
					$IconPath = $DefaultIcon.Substring(0, $DefaultIcon.LastIndexOf(","))
				}
				$IconPath = $IconPath.Trim().Trim('"')

				if ($IconPath -and (Test-Path -LiteralPath ([System.Environment]::ExpandEnvironmentVariables($IconPath))))
				{
					$Icon = $DefaultIcon
					break
				}
			}

			# No valid DefaultIcon: take the first icon from the program executable
			if ((-not $Icon) -and $Program)
			{
				$Icon = "$Program,0"
			}
		}

		[PSCustomObject]@{
			ProgId      = $Association.ProgId
			ProgramPath = $ProgramPath
			Extension   = $Association.Identifier
			Icon        = $Icon
		}
	}

	# -InputObject keeps a JSON array even if there is only one association
	New-Item -Path "$PSScriptRoot\..\Application_Associations.json" -ItemType File -Value (ConvertTo-Json -InputObject @($AllJSON)) -Force

	Remove-Item -Path "$env:TEMP\Application_Associations.xml" -Force
}

<#
	.SYNOPSIS
	Import all Windows associations

	.EXAMPLE
	Import-Associations

	.NOTES
	You need to install all the apps listed in the exported JSON file to restore all associations

	.NOTES
	Current user
#>
function Import-Associations
{
	Add-Type -AssemblyName System.Windows.Forms

	$OpenFileDialog = New-Object -TypeName System.Windows.Forms.OpenFileDialog
	$OpenFileDialog.Filter = "*.json|*.json|{0} (*.*)|*.*" -f $Localization.AllFilesFilter
	# Export-Associations saves Application_Associations.json into the script root folder
	$OpenFileDialog.InitialDirectory = Split-Path -Path $PSScriptRoot -Parent
	$OpenFileDialog.Multiselect = $false

	# Force move the open file dialog to the foreground
	$Focus = New-Object -TypeName System.Windows.Forms.Form -Property @{TopMost = $true}
	$DialogResult = $OpenFileDialog.ShowDialog($Focus)
	$Focus.Dispose()

	# The dialog was closed without selecting a file
	if ($DialogResult -ne "OK")
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -Verbose
		Write-Error -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -ErrorAction SilentlyContinue

		return
	}

	try
	{
		$JSON = Get-Content -Path $OpenFileDialog.FileName -Encoding utf8 -Raw | ConvertFrom-Json
	}
	catch
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.JSONNotValid -f $OpenFileDialog.FileName), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.JSONNotValid -f $OpenFileDialog.FileName), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	$AppxProgIds = @(Get-ChildItem -Path "Registry::HKEY_CLASSES_ROOT\Local Settings\Software\Microsoft\Windows\CurrentVersion\AppModel\PackageRepository\Extensions\ProgIDs" -Name -ErrorAction Ignore)

	# Set-Association adds UserChoice keys to the queue instead of writing them one by one
	# All keys are written by a single powershell_temp.exe launch at the end, so hundreds of associations take seconds, not minutes
	$Global:UserChoiceQueue = [System.Collections.Generic.List[hashtable]]::new()

	try
	{
		foreach ($Item in $JSON)
		{
			Write-Information -MessageData "" -InformationAction Continue

			# UWP apps, ProgIds exported without a program path, and ProgIds registered on this PC are set by ProgId
			# An app registers its ProgIds by itself when it is installed, so they keep their own command, icon and name
			# The exported command is needed only for a ProgId that doesn't exist here, e.g. the one Set-Association created on another PC
			if (($AppxProgIds -contains $Item.ProgId) -or (-not $Item.ProgramPath) -or (Test-Path -Path "Registry::HKEY_CLASSES_ROOT\$($Item.ProgId)"))
			{
				Write-Verbose -Message ($Item.ProgId, $Item.Extension -join " | ") -Verbose

				Set-Association -ProgramPath $Item.ProgId -Extension $Item.Extension
			}
			else
			{
				Write-Verbose -Message ($Item.ProgramPath, $Item.Extension, $Item.Icon -join " | ") -Verbose

				Set-Association -ProgramPath $Item.ProgramPath -Extension $Item.Extension -Icon $Item.Icon
			}
		}
	}
	finally
	{
		Write-UserChoice -Flush
	}
}

<#
	.SYNOPSIS
	Default terminal app

	.PARAMETER WindowsTerminal
	Set Windows Terminal as the default terminal app to host the user interface for command-line applications

	.PARAMETER ConsoleHost
	Set Windows Console Host as the default terminal app to host the user interface for command-line applications

	.EXAMPLE
	DefaultTerminalApp -WindowsTerminal

	.EXAMPLE
	DefaultTerminalApp -ConsoleHost

	.NOTES
	Current user
#>
function DefaultTerminalApp
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "WindowsTerminal"
		)]
		[switch]
		$WindowsTerminal,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "ConsoleHost"
		)]
		[switch]
		$ConsoleHost
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"WindowsTerminal"
		{
			$TerminalPackage = Get-AppxPackage -Name Microsoft.WindowsTerminal
			if (-not $TerminalPackage)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.PackageNotInstalled -f "Windows Terminal"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message (($Localization.PackageNotInstalled -f "Windows Terminal"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			if (-not (Test-Path -Path "HKCU:\Console\%%Startup"))
			{
				New-Item -Path "HKCU:\Console\%%Startup" -Force
			}

			# Find the current GUIDs of Windows Terminal
			Get-ChildItem -Path "HKLM:\SOFTWARE\Classes\PackagedCom\Package\$($TerminalPackage.PackageFullName)\Class" | ForEach-Object -Process {
				$ServerId = $_.GetValue("ServerId")

				if ($ServerId -eq 0)
				{
					New-ItemProperty -Path "HKCU:\Console\%%Startup" -Name DelegationConsole -PropertyType String -Value $_.PSChildName -Force
				}
				elseif ($ServerId -eq 1)
				{
					New-ItemProperty -Path "HKCU:\Console\%%Startup" -Name DelegationTerminal -PropertyType String -Value $_.PSChildName -Force
				}
			}
		}
		"ConsoleHost"
		{
			if (-not (Test-Path -Path "HKCU:\Console\%%Startup"))
			{
				New-Item -Path "HKCU:\Console\%%Startup" -Force
			}

			New-ItemProperty -Path "HKCU:\Console\%%Startup" -Name DelegationConsole -PropertyType String -Value "{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}" -Force
			New-ItemProperty -Path "HKCU:\Console\%%Startup" -Name DelegationTerminal -PropertyType String -Value "{B23D10C0-E52E-411E-9D5B-C09FDF709C7D}" -Force
		}
	}
}

<#
	.SYNOPSIS
	Desktop shortcut creation upon Microsoft Edge update

	.PARAMETER Channels
	List Microsoft Edge channels to prevent desktop shortcut creation upon its update

	.PARAMETER Disable
	Do not prevent desktop shortcut creation upon Microsoft Edge update

	.EXAMPLE
	PreventEdgeShortcutCreation -Channels Stable, Beta, Dev, Canary

	.EXAMPLE
	PreventEdgeShortcutCreation -Disable

	.NOTES
	Machine-wide
#>
function PreventEdgeShortcutCreation
{
	[CmdletBinding()]
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Channels"
		)]
		[ValidateSet("Stable", "Beta", "Dev", "Canary")]
		[string[]]
		$Channels,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not (Get-Package -Name "Microsoft Edge" -ProviderName Programs -ErrorAction Ignore))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.PackageNotInstalled -f "Microsoft Edge"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.PackageNotInstalled -f "Microsoft Edge"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate))
	{
		New-Item -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Force
	}

	foreach ($Channel in $Channels)
	{
		switch ($Channel)
		{
			Stable
			{
				New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}" -PropertyType DWord -Value 0 -Force
				# msedgeupdate.admx is not a default ADMX template
				if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedgeupdate.admx")
				{
					Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}" -Type DWORD -Value 0
				}
			}
			Beta
			{
				if (Get-Package -Name "Microsoft Edge Beta" -ProviderName Programs -ErrorAction Ignore)
				{
					New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{2CD8A007-E189-409D-A2C8-9AF4EF3C72AA}" -PropertyType DWord -Value 0 -Force
					# msedgeupdate.admx is not a default ADMX template
					if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedgeupdate.admx")
					{
						Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{2CD8A007-E189-409D-A2C8-9AF4EF3C72AA}" -Type DWORD -Value 0
					}
				}
			}
			Dev
			{
				if (Get-Package -Name "Microsoft Edge Dev" -ProviderName Programs -ErrorAction Ignore)
				{
					New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{0D50BFEC-CD6A-4F9A-964C-C7416E3ACB10}" -PropertyType DWord -Value 0 -Force
					# msedgeupdate.admx is not a default ADMX template
					if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedgeupdate.admx")
					{
						Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{0D50BFEC-CD6A-4F9A-964C-C7416E3ACB10}" -Type DWORD -Value 0
					}
				}
			}
			Canary
			{
				if (Get-Package -Name "Microsoft Edge Canary" -ProviderName Programs -ErrorAction Ignore)
				{
					New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{65C35B14-6C1D-4122-AC46-7148CC9D6497}" -PropertyType DWord -Value 0 -Force
					# msedgeupdate.admx is not a default ADMX template
					if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedgeupdate.admx")
					{
						Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{65C35B14-6C1D-4122-AC46-7148CC9D6497}" -Type DWORD -Value 0
					}
				}
			}
		}
	}

	if ($Disable)
	{
		$Names = @(
			"CreateDesktopShortcut{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}",
			"CreateDesktopShortcut{2CD8A007-E189-409D-A2C8-9AF4EF3C72AA}",
			"CreateDesktopShortcut{0D50BFEC-CD6A-4F9A-964C-C7416E3ACB10}",
			"CreateDesktopShortcut{65C35B14-6C1D-4122-AC46-7148CC9D6497}"
		)
		Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\EdgeUpdate -Name $Names -Force -ErrorAction Ignore

		if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedgeupdate.admx")
		{
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{56EB18F8-B008-4CBD-B6D2-8C97FE7E9062}"
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{2CD8A007-E189-409D-A2C8-9AF4EF3C72AA}"
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{0D50BFEC-CD6A-4F9A-964C-C7416E3ACB10}"
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\EdgeUpdate -Name "CreateDesktopShortcut{65C35B14-6C1D-4122-AC46-7148CC9D6497}"
		}
	}
}

<#
	.SYNOPSIS
	Back up the system registry to the %SystemRoot%\System32\config\RegBack folder when the PC restarts and create the RegIdleBackup task in Task Scheduler to manage subsequent backups

	.PARAMETER Enable
	Back up the system registry to the %SystemRoot%\System32\config\RegBack folder

	.PARAMETER Disable
	Do not back up the system registry to the %SystemRoot%\System32\config\RegBack folder

	.EXAMPLE
	RegistryBackup -Enable

	.EXAMPLE
	RegistryBackup -Disable

	.NOTES
	Machine-wide
#>
function RegistryBackup
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\Maintenance" -Name MaintenanceDisabled -Force -ErrorAction Ignore
	Get-ScheduledTask -TaskName RegIdleBackup -ErrorAction Ignore | Enable-ScheduledTask -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager" -Name EnablePeriodicBackup -PropertyType DWord -Value 1 -Force
		}
		"Disable"
		{
			Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Configuration Manager" -Name EnablePeriodicBackup -Force -ErrorAction Ignore
		}
	}
}
#endregion System

#region Windows AI

<#
	.SYNOPSIS
	AI features of Windows and its apps

	.PARAMETER Disable
	Disable Recall, Click to Do, and the AI features of Notepad, Paint, Microsoft 365 apps and Microsoft Edge if they are installed

	.PARAMETER Enable
	Enable Recall and restore the default state of the AI features of Windows and its apps

	.EXAMPLE
	WindowsAI -Disable

	.EXAMPLE
	WindowsAI -Enable

	.NOTES
	Click to Do needs a Copilot+ PC

	.NOTES
	Paint: Image Creator, Cocreator and generative fill are turned off. Microsoft gives no policy for generative erase and background removal, so they and the Copilot button stay

	.NOTES
	Paint shows Image Creator only in the regions where Microsoft offers it. Cocreator and generative fill need a built-in AI accelerator (NPU)

	.NOTES
	Microsoft 365 apps: "Experiences that analyze your content" are turned off as a whole, so Designer, Editor suggestions, Translator and dictation are turned off too

	.NOTES
	Microsoft Edge shows that it is managed by your organization, as with any policy

	.NOTES
	Machine-wide. Microsoft 365 apps: current user
#>
function WindowsAI
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI, HKCU:\Software\Policies\Microsoft\Windows\WindowsAI -Name DisableAIDataAnalysis -Force -ErrorAction Ignore
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name AllowRecallEnablement -Force -ErrorAction Ignore
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\PolicyManager\default\WindowsAI\DisableAIDataAnalysis -Name value -PropertyType DWord -Value 0 -Force
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name DisableAIDataAnalysis
	Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\WindowsAI -Name DisableAIDataAnalysis
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name AllowRecallEnablement

	# Click to Do needs a Copilot+ PC: on another PC it does not open, even if the PC has a built-in AI accelerator (NPU)
	# Windows is asked the way Click to Do asks it. If Windows gives no answer, a built-in AI accelerator is looked for
	$CopilotPlusPC = [WinAPI.HardwareRequirements]::IsCopilotPlusPC()
	if ($null -eq $CopilotPlusPC)
	{
		$CopilotPlusPC = [bool](Get-CimInstance -Namespace root/CIMV2 -ClassName Win32_PnPEntity | Where-Object -FilterScript {($null -ne $_.ClassGuid) -and ($_.PNPClass -eq "ComputeAccelerator")})
	}

	if (-not $CopilotPlusPC)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message $Localization.PCNPUSupport -Verbose
		Write-Error -Message $Localization.PCNPUSupport -ErrorAction SilentlyContinue
	}

	Write-Information -MessageData "" -InformationAction Continue
	# Extract localized "Please wait..." string from %SystemRoot%\System32\shell32.dll
	Write-Verbose -Message ([WinAPI.GetStrings]::GetString(12612)) -Verbose

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			# Disable Recall
			Disable-WindowsOptionalFeature -Online -FeatureName Recall -NoRestart -Verbose

			# Click to Do: actions on what is on the screen, offered by Win+Click or Win+Q
			if ($CopilotPlusPC)
			{
				if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI))
				{
					New-Item -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Force
				}
				New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name DisableClickToDo -PropertyType DWord -Value 1 -Force
				Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name DisableClickToDo -Type DWORD -Value 1
			}

			# Copilot (writing, summarizing and rewriting) in Notepad. Notepad 11.2503.16.0 or later reads the policy
			if (Get-AppxPackage -Name Microsoft.WindowsNotepad -AllUsers)
			{
				if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\WindowsNotepad))
				{
					New-Item -Path HKLM:\SOFTWARE\Policies\WindowsNotepad -Force
				}
				New-ItemProperty -Path HKLM:\SOFTWARE\Policies\WindowsNotepad -Name DisableAIFeatures -PropertyType DWord -Value 1 -Force

				# WindowsNotepad.admx is not a default ADMX template
				if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\WindowsNotepad.admx")
				{
					Add-Policy -Scope Computer -Path SOFTWARE\Policies\WindowsNotepad -Name DisableAIFeatures -Type DWORD -Value 1
				}
			}

			# Image Creator, Cocreator and generative fill in Paint. Paint reads the policies when it starts
			# Microsoft gives no policy for generative erase and background removal, so they and the Copilot button stay
			if (Get-AppxPackage -Name Microsoft.Paint -AllUsers)
			{
				if (-not (Test-Path -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint))
				{
					New-Item -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint -Force
				}

				foreach ($Name in @("DisableImageCreator", "DisableCocreator", "DisableGenerativeFill"))
				{
					New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint -Name $Name -PropertyType DWord -Value 1 -Force
					Add-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint -Name $Name -Type DWORD -Value 1
				}
			}

			# Copilot in the apps of a Microsoft 365 subscription. Office 2021 and 2024 have no Copilot, so their Click-to-Run IDs do not start with "O365".
			# Microsoft documents no policy for Copilot itself. Copilot is one of the "experiences that analyze your content", and this policy turns them all off,
			# so Designer, Editor suggestions, Translator and dictation are turned off too. The policy applies to the current user
			if ((Get-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Office\ClickToRun\Configuration -Name ProductReleaseIds -ErrorAction Ignore).ProductReleaseIds -match "O365")
			{
				if (-not (Test-Path -Path HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Privacy))
				{
					New-Item -Path HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Privacy -Force
				}
				# 1 is enabled, 2 is disabled
				New-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Privacy -Name UserContentDisabled -PropertyType DWord -Value 2 -Force

				# office16.admx is not a default ADMX template
				if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\office16.admx")
				{
					Add-Policy -Scope User -Path Software\Policies\Microsoft\Office\16.0\Common\Privacy -Name UserContentDisabled -Type DWORD -Value 2
				}
			}

			# Copilot and the other AI features of Microsoft Edge. Every policy is on Microsoft Learn: https://learn.microsoft.com/deployedge/microsoft-edge-policies
			# Policies that apply only to work accounts (Microsoft Entra ID) are not set. Microsoft Edge reads the policies when it starts
			if (Get-Package -Name "Microsoft Edge" -ProviderName Programs -ErrorAction Ignore)
			{
				if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\Microsoft\Edge))
				{
					New-Item -Path HKLM:\SOFTWARE\Policies\Microsoft\Edge -Force
				}

				$EdgePolicies = [ordered]@{
					# Copilot entry points on the new tab page
					NewTabPageBingChatEnabled           = 0
					# Copilot chat suggestions in the address bar
					CopilotAddressBarSuggestionsEnabled = 0
					# Copilot browsing actions on behalf of the user
					CopilotCoworkToolActionsEnabled     = 0
					# Remix
					RemixAvailability                   = 0
					# Interactive Brief that Copilot makes from the content of the tabs
					BlueprintGWAAvailability            = 0
					# AI search in the browsing history. Only exact match is left
					EdgeHistoryAISearchEnabled          = 0
					# AI generated themes
					AIGenThemesEnabled                  = 0
					# Built-in AI APIs for websites
					BuiltInAIAPIsEnabled                = 0
					# The local generative AI model. 1 is not to download it and to delete the downloaded one
					GenAILocalFoundationalModelSettings = 1
				}
				foreach ($Name in $EdgePolicies.Keys)
				{
					New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Edge -Name $Name -PropertyType DWord -Value $EdgePolicies[$Name] -Force

					# msedge.admx is not a default ADMX template
					if (Test-Path -Path "$env:SystemRoot\PolicyDefinitions\msedge.admx")
					{
						Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Edge -Name $Name -Type DWORD -Value $EdgePolicies[$Name]
					}
				}
			}
		}
		"Enable"
		{
			# Enable Recall
			Enable-WindowsOptionalFeature -Online -FeatureName Recall -All -NoRestart -Verbose

			# Click to Do. Its policies are removed on any PC, so a value left from a Copilot+ PC does not stay
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI, HKCU:\Software\Policies\Microsoft\Windows\WindowsAI -Name DisableClickToDo -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\WindowsAI -Name DisableClickToDo
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\WindowsAI -Name DisableClickToDo

			# Copilot in Notepad
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\WindowsNotepad -Name DisableAIFeatures -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\WindowsNotepad -Name DisableAIFeatures

			# Image Creator, Cocreator and generative fill in Paint
			$PaintPolicies = @("DisableImageCreator", "DisableCocreator", "DisableGenerativeFill")
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint -Name $PaintPolicies -Force -ErrorAction Ignore
			foreach ($Name in $PaintPolicies)
			{
				Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Paint -Name $Name
			}

			# Copilot and the other experiences that analyze your content in Microsoft 365 apps
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Office\16.0\Common\Privacy -Name UserContentDisabled -Force -ErrorAction Ignore
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Office\16.0\Common\Privacy -Name UserContentDisabled

			# Copilot and the other AI features of Microsoft Edge
			$EdgePolicies = @(
				"NewTabPageBingChatEnabled",
				"CopilotAddressBarSuggestionsEnabled",
				"CopilotCoworkToolActionsEnabled",
				"RemixAvailability",
				"BlueprintGWAAvailability",
				"EdgeHistoryAISearchEnabled",
				"AIGenThemesEnabled",
				"BuiltInAIAPIsEnabled",
				"GenAILocalFoundationalModelSettings"
			)
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Edge -Name $EdgePolicies -Force -ErrorAction Ignore
			foreach ($Name in $EdgePolicies)
			{
				Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Edge -Name $Name
			}
		}
	}
}
#endregion Windows AI

#region UWP apps

<#
	.SYNOPSIS
	Uninstall UWP apps

	.PARAMETER AllUsers
	The "AllUsers" argument checks the box to uninstall packages for all users

	.EXAMPLE
	Uninstall-UWPApps

	.EXAMPLE
	Uninstall-UWPApps -AllUsers

	.NOTES
	Load the WinRT.Runtime.dll and Microsoft.Windows.SDK.NET.dll assemblies in the current session to get localized UWP app names

	.LINK
	https://github.com/microsoft/CsWinRT
	https://www.nuget.org/packages/Microsoft.Windows.SDK.NET.Ref

	.NOTES
	Current user
#>
function Uninstall-UWPApps
{
	[CmdletBinding()]
	param
	(
		[Parameter(Mandatory = $false)]
		[switch]
		$AllUsers
	)

	Add-Type -AssemblyName "$PSScriptRoot\Binaries\WinRT.Runtime.dll"
	Add-Type -AssemblyName "$PSScriptRoot\Binaries\Microsoft.Windows.SDK.NET.dll"

	# The following UWP apps will have their checkboxes unchecked
	$UncheckedAppxPackages = @(
		# Windows Media Player
		"Microsoft.ZuneMusic",

		# Screen Sketch
		"Microsoft.ScreenSketch",

		# Photos (and Video Editor)
		"Microsoft.Windows.Photos",

		# Calculator
		"Microsoft.WindowsCalculator",

		# Windows Camera
		"Microsoft.WindowsCamera",

		# XBOX Identity Provider
		"Microsoft.XboxIdentityProvider",

		# XBOX
		"Microsoft.GamingApp",

		# XBOX Console Companion
		"Microsoft.XboxApp",

		# XBOX Hub
		"Microsoft.XboxInsider",
		"Microsoft.Xbox",

		# Paint
		"Microsoft.Paint",

		# XBOX Live
		"Microsoft.Xbox.TCUI",

		# XBOX Game Speech Window
		"Microsoft.XboxSpeechToTextOverlay",

		# XBOX Game Bar
		"Microsoft.XboxGamingOverlay",

		# XBOX Gaming Services
		"Microsoft.GamingServices",

		# XBOX Game Bar Plugin
		"Microsoft.XboxGameOverlay"
	)

	# The following UWP apps will be excluded from the display
	$ExcludedAppxPackages = @(
		# Dolby Access
		"DolbyLaboratories.DolbyAccess",
		"DolbyLaboratories.DolbyDigitalPlusDecoderOEM",

		# AMD Radeon Software
		"AdvancedMicroDevicesInc-2.AMDRadeonSoftware",

		# Intel Graphics Control Center
		"AppUp.IntelGraphicsControlPanel",
		"AppUp.IntelGraphicsExperience",

		# ELAN Touchpad
		"ELANMicroelectronicsCorpo.ELANTouchpadforThinkpad",
		"ELANMicroelectronicsCorpo.ELANTrackPointforThinkpa",

		# Microsoft Application Compatibility Enhancements
		"Microsoft.ApplicationCompatibilityEnhancements",

		# AVC Encoder Video Extension
		"Microsoft.AVCEncoderVideoExtension",

		# Microsoft Desktop App Installer
		"Microsoft.DesktopAppInstaller",

		# Store Experience Host
		"Microsoft.StorePurchaseApp",

		"MicrosoftWindows.Client.AIX",

		# Cross Device Experience Host
		"MicrosoftWindows.CrossDevice",

		# Notepad
		"Microsoft.WindowsNotepad",

		# Microsoft Store
		"Microsoft.WindowsStore",

		# Windows Terminal
		"Microsoft.WindowsTerminal",
		"Microsoft.WindowsTerminalPreview",

		# Web Media Extensions
		"Microsoft.WebMediaExtensions",

		# AV1 Video Extension
		"Microsoft.AV1VideoExtension",

		# Windows Subsystem for Linux
		"MicrosoftCorporationII.WindowsSubsystemForLinux",

		# HEVC Video Extensions from Device Manufacturer
		"Microsoft.HEVCVideoExtension",

		# Raw Image Extension
		"Microsoft.RawImageExtension",

		# HEIF Image Extensions
		"Microsoft.HEIFImageExtension",

		# MPEG-2 Video Extension
		"Microsoft.MPEG2VideoExtension",

		# VP9 Video Extensions
		"Microsoft.VP9VideoExtensions",

		# Webp Image Extensions
		"Microsoft.WebpImageExtension",

		# PowerShell
		"Microsoft.PowerShell",

		# NVIDIA Control Panel
		"NVIDIACorp.NVIDIAControlPanel",

		# Realtek Audio Console
		"RealtekSemiconductorCorp.RealtekAudioControl",

		# Synaptics
		"SynapticsIncorporated.SynapticsControlPanel",
		"SynapticsIncorporated.241916F58D6E7",
		"ELANMicroelectronicsCorpo.TrackPoint",

		# XBOX Game UI
		"Microsoft.XboxGameCallableUI"
	)

	# Get all packages
	$PackagesIds = [Windows.Management.Deployment.PackageManager]::new().FindPackages() | Select-Object -Property DisplayName -ExpandProperty Id | Select-Object -Property Name, DisplayName

	# Resource packages may have an empty DisplayName, so take the first non-empty value for each package name
	$DisplayNames = @{}
	foreach ($PackageId in $PackagesIds)
	{
		if ($PackageId.DisplayName -and (-not $DisplayNames[$PackageId.Name]))
		{
			$DisplayNames[$PackageId.Name] = $PackageId.DisplayName
		}
	}

	Add-Type -AssemblyName PresentationCore, PresentationFramework

[xml]$XAML = @'
<Window
	xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
	xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
	Width="480" Height="640" MinWidth="400" MinHeight="400"
	WindowStartupLocation="CenterScreen" Topmost="True"
	FontFamily="Segoe UI" FontSize="14" Background="#F3F3F3">
	<Window.Resources>
		<Style TargetType="CheckBox">
			<Setter Property="VerticalContentAlignment" Value="Center"/>
		</Style>
	</Window.Resources>
	<Grid>
		<Grid.RowDefinitions>
			<RowDefinition Height="Auto"/>
			<RowDefinition Height="*"/>
			<RowDefinition Height="Auto"/>
		</Grid.RowDefinitions>
		<Border Grid.Row="0" Background="#FFFFFF" BorderBrush="#E0E0E0" BorderThickness="0,0,0,1" Padding="16,12">
			<CheckBox Name="CheckBoxAllUsers">
				<TextBlock Name="TextBlockRemoveForAll"/>
			</CheckBox>
		</Border>
		<ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
			<StackPanel Name="PanelPackages" Margin="16,8"/>
		</ScrollViewer>
		<Border Grid.Row="2" Background="#FFFFFF" BorderBrush="#E0E0E0" BorderThickness="0,1,0,0" Padding="16,12">
			<Button Name="ButtonUninstall" HorizontalAlignment="Right" Padding="24,6" IsEnabled="False"/>
		</Border>
	</Grid>
</Window>
'@

	$Form = [System.Windows.Markup.XamlReader]::Load((New-Object -TypeName System.Xml.XmlNodeReader -ArgumentList $XAML))

	$CheckBoxAllUsers      = $Form.FindName("CheckBoxAllUsers")
	$TextBlockRemoveForAll = $Form.FindName("TextBlockRemoveForAll")
	$PanelPackages         = $Form.FindName("PanelPackages")
	$ButtonUninstall       = $Form.FindName("ButtonUninstall")

	$Form.Title                 = $Localization.UWPAppsTitle
	$ButtonUninstall.Content    = $Localization.Uninstall
	$TextBlockRemoveForAll.Text = $Localization.UninstallUWPForAll

	# "Uninstall" is active if at least one package is checked
	$UpdateState = {
		$ButtonUninstall.IsEnabled = [bool]($PanelPackages.Children | Where-Object -FilterScript {$_.IsChecked})
	}

	# Populating the list of applications for the current user or for all users
	$FillList = {
		$PanelPackages.Children.Clear()

		$ForAllUsers = [bool]$CheckBoxAllUsers.IsChecked
		$AppxPackages = @(Get-AppxPackage -PackageTypeFilter Bundle -AllUsers:$ForAllUsers | Where-Object -FilterScript {(-not $_.NonRemovable) -and (-not $_.IsFramework) -and ($_.SignatureKind -ne "System")})

		# The -PackageTypeFilter Bundle doesn't contain these packages, so we add them manually
		$Packages = @(
			# Outlook
			"Microsoft.OutlookForWindows",

			# Microsoft Teams
			"MSTeams",

			# XBOX Game Bar
			"Microsoft.XboxGamingOverlay"
		)
		foreach ($Package in $Packages)
		{
			# If the package has already been added to the list as a Bundle, do not add its main package: it will be removed along with the Bundle
			if ($AppxPackages.Name -notcontains $Package)
			{
				$AppxPackages += Get-AppxPackage -Name $Package -AllUsers:$ForAllUsers
			}
		}

		# Some packages have x64/x86 versions if we use -AllUsers
		$Items = foreach ($Group in ($AppxPackages | Group-Object -Property Name))
		{
			$Name = $Group.Name

			if ($ExcludedAppxPackages | Where-Object -FilterScript {$Name -like $_})
			{
				continue
			}

			if ($DisplayNames[$Name])
			{
				$DisplayName = $DisplayNames[$Name]
			}
			else
			{
				$DisplayName = $Name
			}

			[PSCustomObject]@{
				Name             = $Name
				DisplayName      = $DisplayName
				PackageFullNames = [string[]]($Group.Group.PackageFullName | Sort-Object -Unique)
				IsChecked        = -not ($UncheckedAppxPackages | Where-Object -FilterScript {$Name -like $_})
			}
		}

		foreach ($Item in ($Items | Sort-Object -Property DisplayName))
		{
			$TextBlockDisplayName = New-Object -TypeName System.Windows.Controls.TextBlock
			$TextBlockDisplayName.Text = $Item.DisplayName

			$TextBlockName = New-Object -TypeName System.Windows.Controls.TextBlock
			$TextBlockName.Text = $Item.Name
			$TextBlockName.FontSize = 12
			$TextBlockName.Foreground = "#808080"

			$StackPanel = New-Object -TypeName System.Windows.Controls.StackPanel
			$StackPanel.Margin = "6,0,0,0"
			$StackPanel.Children.Add($TextBlockDisplayName) | Out-Null
			$StackPanel.Children.Add($TextBlockName) | Out-Null

			$CheckBox = New-Object -TypeName System.Windows.Controls.CheckBox
			$CheckBox.Margin = "0,4"
			$CheckBox.Content = $StackPanel
			$CheckBox.IsChecked = $Item.IsChecked
			$CheckBox.Tag = $Item
			$CheckBox.Add_Click($UpdateState)

			$PanelPackages.Children.Add($CheckBox) | Out-Null
		}

		& $UpdateState
	}

	$CheckBoxAllUsers.Add_Click({& $FillList})

	$ButtonUninstall.Add_Click({$Form.DialogResult = $true})

	$CheckBoxAllUsers.IsChecked = $AllUsers.IsPresent

	& $FillList

	if ($PanelPackages.Children.Count -eq 0)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.NoUWPAppsFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.NoUWPAppsFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	$Form.ShowDialog() | Out-Null

	# Emulate sending the Backspace key to prevent the console window from freezing
	Send-ConsoleBackspace

	if (-not $Form.DialogResult)
	{
		return
	}

	$ForAllUsers = [bool]$CheckBoxAllUsers.IsChecked
	$SelectedPackages = $PanelPackages.Children | Where-Object -FilterScript {$_.IsChecked}

	foreach ($CheckBox in $SelectedPackages)
	{
		Write-Verbose -Message $CheckBox.Tag.DisplayName -Verbose

		foreach ($PackageFullName in $CheckBox.Tag.PackageFullNames)
		{
			$Parameters = @{
				Package  = $PackageFullName
				AllUsers = $ForAllUsers
			}
			Remove-AppxPackage @Parameters
		}
	}
}
#endregion UWP apps

#region Gaming

<#
	.SYNOPSIS
	XBOX Game Bar

	.PARAMETER Disable
	Disable XBOX Game Bar

	.PARAMETER Enable
	Enable XBOX Game Bar

	.EXAMPLE
	XBOXGameBar -Disable

	.EXAMPLE
	XBOXGameBar -Enable

	.NOTES
	To prevent the "You'll need a new app to open this ms-gamingoverlay" warning from popping up, you need to disable the XBOX Game Bar app, even if you uninstalled it before

	.NOTES
	Current user
#>
function XBOXGameBar
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR -Name AppCaptureEnabled -PropertyType DWord -Value 0 -Force
			New-ItemProperty -Path HKCU:\System\GameConfigStore -Name GameDVR_Enabled -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR -Name AppCaptureEnabled -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\System\GameConfigStore -Name GameDVR_Enabled -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	XBOX Game Bar tips

	.PARAMETER Disable
	Disable XBOX Game Bar tips

	.PARAMETER Enable
	Enable XBOX Game Bar tips

	.EXAMPLE
	XBOXGameTips -Disable

	.EXAMPLE
	XBOXGameTips -Enable

	.NOTES
	Current user
#>
function XBOXGameTips
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	if (-not (Get-AppxPackage -Name Microsoft.XboxGamingOverlay))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.PackageNotInstalled -f "XBOX Game Bar"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.PackageNotInstalled -f "XBOX Game Bar"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	if (-not (Test-Path -Path HKCU:\Software\Microsoft\GameBar))
	{
		New-Item -Path HKCU:\Software\Microsoft\GameBar -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			New-ItemProperty -Path HKCU:\Software\Microsoft\GameBar -Name ShowStartupPanel -PropertyType DWord -Value 0 -Force
		}
		"Enable"
		{
			# The tips need XBOX Game Bar: tell if it was turned off
			$ChangedFunctions = @()
			if (([Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\GameDVR", "AppCaptureEnabled", $null) -eq 0) -and ([Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\System\GameConfigStore", "GameDVR_Enabled", $null) -eq 0))
			{
				$ChangedFunctions += "XBOXGameBar"
			}
			if ($ChangedFunctions)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -Verbose
				Write-Error -Message ($Localization.LinkedFunctionsChanged -f $MyInvocation.Line.Trim(), ($ChangedFunctions -join ", ")) -ErrorAction SilentlyContinue
			}

			# We need to turn XBOX Game Bar first
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\GameDVR -Name AppCaptureEnabled -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKCU:\System\GameConfigStore -Name GameDVR_Enabled -PropertyType DWord -Value 1 -Force

			New-ItemProperty -Path HKCU:\Software\Microsoft\GameBar -Name ShowStartupPanel -PropertyType DWord -Value 1 -Force
		}
	}
}

<#
	.SYNOPSIS
	Hardware-accelerated GPU scheduling

	.PARAMETER Enable
	Enable hardware-accelerated GPU scheduling

	.PARAMETER Disable
	Disable hardware-accelerated GPU scheduling

	.EXAMPLE
	GPUScheduling -Enable

	.EXAMPLE
	GPUScheduling -Disable

	.NOTES
	Only with a dedicated GPU and WDDM version 2.7 or higher

	.NOTES
	Machine-wide
#>
function GPUScheduling
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Checking whether Windows is not installed on a virtual machine
			$ComputerSystemModel = (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_ComputerSystem).Model
			if ($ComputerSystemModel -match "Virtual")
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.VirtualMachineDetected, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.VirtualMachineDetected, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			# Checking whether PC has an external graphics card
			$AdapterDACType = Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_VideoController | Where-Object -FilterScript {($_.AdapterDACType -ne "Internal") -and ($null -ne $_.AdapterDACType)}
			if (-not $AdapterDACType)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.DedicatedGPUNotFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.DedicatedGPUNotFound, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			# Checking whether WDDM version is 2.7 or higher
			$WddmVersion_Min = [Microsoft.Win32.Registry]::GetValue("HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\GraphicsDrivers\FeatureSetUsage", "WddmVersion_Min", $null)
			if ($WddmVersion_Min -lt 2700)
			{
				# InvariantCulture keeps the dot in every locale
				$WddmVersion = ($WddmVersion_Min / 1000).ToString("0.0", [System.Globalization.CultureInfo]::InvariantCulture)

				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message (($Localization.WDDMVersionUnsupported -f $WddmVersion), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message (($Localization.WDDMVersionUnsupported -f $WddmVersion), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers -Name HwSchMode -PropertyType DWord -Value 2 -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers -Name HwSchMode -PropertyType DWord -Value 1 -Force
		}
	}
}
#endregion Gaming

#region Scheduled tasks

<#
	.SYNOPSIS
	The "Windows Cleanup" scheduled task for cleaning up unused Windows files and updates

	.PARAMETER Register
	Create the "Windows Cleanup" scheduled task for cleaning up unused Windows files and updates

	.PARAMETER Delete
	Delete the "Windows Cleanup" and "Windows Cleanup Notification" scheduled tasks for cleaning up unused Windows files and updates

	.EXAMPLE
	CleanupTask -Register

	.EXAMPLE
	CleanupTask -Delete

	.NOTES
	A native interactive toast notification pops up every 30 days

	.NOTES
	Current user
#>
function CleanupTask
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Register"
		)]
		[switch]
		$Register,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Delete"
		)]
		[switch]
		$Delete
	)

	$Paths = @(
		"$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup.vbs",
		"$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup_Notification.vbs"
	)
	Remove-Item -Path $Paths -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Register"
		{
			# Enable notifications
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications -Name ToastEnabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.ActionCenter.SmartOptOut -Name Enable -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Sophia -Name ShowBanner, ShowInActionCenter, Enabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications -Name EnableAccountNotifications -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications -Name NoToastApplicationNotification -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter

			Get-ChildItem -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches | ForEach-Object -Process {
				Remove-ItemProperty -Path $_.PsPath -Name StateFlags1337 -Force -ErrorAction Ignore
			}

			$VolumeCaches = @(
				"BranchCache",
				"Delivery Optimization Files",
				"Device Driver Packages",
				"Language Pack",
				"Previous Installations",
				"Setup Log Files",
				"System error memory dump files",
				"System error minidump files",
				"Temporary Files",
				"Temporary Setup Files",
				"Update Cleanup",
				"Upgrade Discarded Files",
				"Windows Defender",
				"Windows ESD installation files",
				"Windows Upgrade Log Files"
			)
			foreach ($VolumeCache in $VolumeCaches)
			{
				if (-not (Test-Path -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\$VolumeCache"))
				{
					New-Item -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\$VolumeCache" -Force
				}
				New-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches\$VolumeCache" -Name StateFlags1337 -PropertyType DWord -Value 2 -Force
			}

			if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia))
			{
				New-Item -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Force
			}
			# Register app
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name DisplayName -Value Sophia -PropertyType String -Force
			# Determines whether the app can be seen in Settings where the user can turn notifications on or off
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name ShowInSettings -Value 0 -PropertyType DWord -Force

			# Register the "WindowsCleanup" protocol to be able to run the scheduled task by clicking the "Run" button in a toast
			if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup\shell\open\command))
			{
				New-Item -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup\shell\open\command -Force
			}
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup -Name "(default)" -PropertyType String -Value "URL:WindowsCleanup" -Force
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup -Name "URL Protocol" -PropertyType String -Value "" -Force
			# https://learn.microsoft.com/en-us/windows/win32/api/shlwapi/ne-shlwapi-filetypeattributeflags
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup -Name EditFlags -PropertyType DWord -Value 2162688 -Force

			# Start the "Windows Cleanup" task if the "Run" button clicked
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\WindowsCleanup\shell\open\command -Name "(default)" -PropertyType String -Value 'powershell.exe -Command "& {Start-ScheduledTask -TaskPath ''\Sophia\'' -TaskName ''Windows Cleanup''}"' -Force

			$CleanupTaskPS = @"
# https://github.com/farag2/Sophia-Script-for-Windows
# https://t.me/sophia_chat

Get-Process -Name cleanmgr, Dism, DismHost -ErrorAction Ignore | Stop-Process -Force

`$ProcessInfo = New-Object -TypeName System.Diagnostics.ProcessStartInfo
`$ProcessInfo.FileName = "`$env:SystemRoot\System32\cleanmgr.exe"
`$ProcessInfo.Arguments = "/sagerun:1337"
`$ProcessInfo.UseShellExecute = `$true
`$ProcessInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Minimized

`$Process = New-Object -TypeName System.Diagnostics.Process
`$Process.StartInfo = `$ProcessInfo
`$Process.Start() | Out-Null

# Wait until Disk Cleanup is closed: DISM works with the same component store
`$Process.WaitForExit()

`$ProcessInfo = New-Object -TypeName System.Diagnostics.ProcessStartInfo
`$ProcessInfo.FileName = "`$env:SystemRoot\System32\Dism.exe"
`$ProcessInfo.Arguments = "/Online /English /Cleanup-Image /StartComponentCleanup /NoRestart"
`$ProcessInfo.UseShellExecute = `$true
`$ProcessInfo.WindowStyle = [System.Diagnostics.ProcessWindowStyle]::Minimized

`$Process = New-Object -TypeName System.Diagnostics.Process
`$Process.StartInfo = `$ProcessInfo
`$Process.Start() | Out-Null
"@

			# Save script in UTF8 with BOM
			if (-not (Test-Path -Path $env:SystemRoot\System32\Tasks\Sophia))
			{
				New-Item -Path $env:SystemRoot\System32\Tasks\Sophia -ItemType Directory -Force
			}
			Set-Content -Path "$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup.ps1" -Value $CleanupTaskPS -Encoding utf8BOM -Force

			# Create the "Windows Cleanup" task
			# We use conhost.exe with an undocumented "--headless" argument to suppress console appearing
			$Action     = New-ScheduledTaskAction -Execute conhost.exe -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File $env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup.ps1"
			$Settings   = New-ScheduledTaskSettingsSet -Compatibility Win8 -StartWhenAvailable
			$Principal  = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$env:USERNAME" -LogonType Interactive -RunLevel Highest
			$Parameters = @{
				TaskName    = "Windows Cleanup"
				TaskPath    = "Sophia"
				Principal   = $Principal
				Action      = $Action
				Description = $Localization.CleanupTaskDescription, ($Localization.ScheduledTaskLoggedInUserNotification -f $env:USERNAME) -join " "
				Settings    = $Settings
			}
			Register-ScheduledTask @Parameters -Force

			# Set author for scheduled task
			$Task = Get-ScheduledTask -TaskPath "\Sophia\" -TaskName "Windows Cleanup"
			$Task.Author = "Team Sophia"
			$Task.Principal.UserId = "$env:COMPUTERNAME\$env:USERNAME"
			$Task | Set-ScheduledTask

			$ToastNotificationPS = @"
# https://github.com/farag2/Sophia-Script-for-Windows
# https://t.me/sophia_chat

# Get Quiet Hours status
`$CompilerParameters                  = [System.CodeDom.Compiler.CompilerParameters]::new("System.dll")
`$CompilerParameters.TempFiles        = [System.CodeDom.Compiler.TempFileCollection]::new(`$env:TEMP, `$false)
`$CompilerParameters.GenerateInMemory = `$true
`$Signature = @{
	Namespace          = "WinAPI"
	Name               = "QuietHours"
	Language           = "CSharp"
	CompilerParameters = `$CompilerParameters
	MemberDefinition   = @""
[DllImport("ntdll.dll")]
private static extern uint NtQueryWnfStateData(
	ref ulong StateName,
	IntPtr TypeId,
	IntPtr ExplicitScope,
	out uint ChangeStamp,
	out int Buffer,
	ref uint BufferSize
);

// WNF_SHEL_QUIETHOURS_ACTIVE_PROFILE_CHANGED
public static int GetState()
{
	ulong stateName = 0x0D83063EA3BF1C75;
	uint size = sizeof(int);
	uint stamp;
	int state;
	uint status = NtQueryWnfStateData(ref stateName, IntPtr.Zero, IntPtr.Zero, out stamp, out state, ref size);
	return (status == 0) ? state : -1;
}
""@
}

if (-not ("WinAPI.QuietHours" -as [type]))
{
	Add-Type @Signature
}

# Wait until it will be 0. -1 means the state cannot be received
while ([WinAPI.QuietHours]::GetState() -gt 0)
{
	Start-Sleep -Seconds 600
}

[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null

[xml]`$ToastTemplate = @""
<toast duration="Long">
	<visual>
		<binding template="ToastGeneric">
			<text>$($Localization.CleanupTaskNotificationTitle)</text>
			<group>
				<subgroup>
					<text hint-style="body" hint-wrap="true">$($Localization.CleanupTaskNotificationEvent)</text>
				</subgroup>
			</group>
		</binding>
	</visual>
	<audio src="ms-winsoundevent:notification.default" />
	<actions>
		<action content="$($Localization.Run)" arguments="WindowsCleanup:" activationType="protocol"/>
		<action content="" arguments="dismiss" activationType="system"/>
	</actions>
</toast>
""@

`$ToastXml = [Windows.Data.Xml.Dom.XmlDocument]::New()
`$ToastXml.LoadXml(`$ToastTemplate.OuterXml)

`$ToastMessage = [Windows.UI.Notifications.ToastNotification]::New(`$ToastXML)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("Sophia").Show(`$ToastMessage)
"@

			# Save in UTF8 with BOM
			# Replace here-string double quotes with single ones
			Set-Content -Path "$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup_Notification.ps1" -Value $ToastNotificationPS.Replace('@""', '@"').Replace('""@', '"@') -Encoding utf8BOM -Force

			# Create "Windows Cleanup Notification" task
			# We use conhost.exe with an undocumented "--headless" argument to suppress console appearing
			$Action     = New-ScheduledTaskAction -Execute conhost.exe -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File $env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup_Notification.ps1"
			$Settings   = New-ScheduledTaskSettingsSet -Compatibility Win8 -StartWhenAvailable
			$Principal  = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$env:USERNAME" -LogonType Interactive -RunLevel Highest
			$Trigger    = New-ScheduledTaskTrigger -Daily -DaysInterval 30 -At 9pm
			$Parameters = @{
				TaskName    = "Windows Cleanup Notification"
				TaskPath    = "Sophia"
				Action      = $Action
				Settings    = $Settings
				Principal   = $Principal
				Trigger     = $Trigger
				Description = $Localization.CleanupNotificationTaskDescription, ($Localization.ScheduledTaskLoggedInUserNotification -f $env:USERNAME) -join " "
			}
			Register-ScheduledTask @Parameters -Force

			# Set author for scheduled task
			$Task = Get-ScheduledTask -TaskPath "\Sophia\" -TaskName "Windows Cleanup Notification"
			$Task.Author = "Team Sophia"
			$Task.Principal.UserId = "$env:COMPUTERNAME\$env:USERNAME"
			$Task | Set-ScheduledTask

			$Global:ScheduledTasks = $true

			Write-Warning -Message $Localization.CleanupTaskCLIDescription
			Write-Error -Message $Localization.CleanupTaskCLIDescription -ErrorAction SilentlyContinue
		}
		"Delete"
		{
			Unregister-ScheduledTask -TaskPath "\Sophia\" -TaskName "Windows Cleanup", "Windows Cleanup Notification" -Confirm:$false -ErrorAction Ignore

			Get-ChildItem -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer\VolumeCaches | ForEach-Object -Process {
				Remove-ItemProperty -Path $_.PsPath -Name StateFlags1337 -Force -ErrorAction Ignore
			}

			# Remove files first, otherwise the folder cannot be removed if there are no tasks left in it
			$Paths = @(
				"$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup_Notification.ps1",
				"$env:SystemRoot\System32\Tasks\Sophia\Windows_Cleanup.ps1",
				"Registry::HKEY_CLASSES_ROOT\WindowsCleanup"
			)
			Remove-Item -Path $Paths -Recurse -Force -ErrorAction Ignore

			# Remove folder in Task Scheduler if there are no tasks left in it
			if (Test-Path -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\Sophia")
			{
				$ScheduleService = New-Object -ComObject Schedule.Service
				$ScheduleService.Connect()

				if ($ScheduleService.GetFolder("Sophia").GetTasks(0).Count -eq 0)
				{
					$ScheduleService.GetFolder("\").DeleteFolder("Sophia", $null)
				}
			}
		}
	}
}

<#
	.SYNOPSIS
	The "SoftwareDistribution" scheduled task for cleaning up the %SystemRoot%\SoftwareDistribution\Download folder

	.PARAMETER Register
	Create the "SoftwareDistribution" scheduled task for cleaning up the %SystemRoot%\SoftwareDistribution\Download folder

	.PARAMETER Delete
	Delete the "SoftwareDistribution" scheduled task for cleaning up the %SystemRoot%\SoftwareDistribution\Download folder

	.EXAMPLE
	SoftwareDistributionTask -Register

	.EXAMPLE
	SoftwareDistributionTask -Delete

	.NOTES
	The task will wait until the Windows Update service finishes running. The task runs every 90 days

	.NOTES
	Current user
#>
function SoftwareDistributionTask
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Register"
		)]
		[switch]
		$Register,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Delete"
		)]
		[switch]
		$Delete
	)

	Remove-Item -Path "$env:SystemRoot\System32\Tasks\Sophia\SoftwareDistributionTask.vbs" -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Register"
		{
			# Enable notifications
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications -Name ToastEnabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.ActionCenter.SmartOptOut -Name Enable -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Sophia -Name ShowBanner, ShowInActionCenter, Enabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications -Name EnableAccountNotifications -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications -Name NoToastApplicationNotification -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter

			if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia))
			{
				New-Item -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Force
			}
			# Register app
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name DisplayName -Value Sophia -PropertyType String -Force
			# Determines whether the app can be seen in Settings where the user can turn notifications on or off
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name ShowInSettings -Value 0 -PropertyType DWord -Force

			$SoftwareDistributionTaskPS = @"
# https://github.com/farag2/Sophia-Script-for-Windows
# https://t.me/sophia_chat

# Get Quiet Hours status
`$CompilerParameters                  = [System.CodeDom.Compiler.CompilerParameters]::new("System.dll")
`$CompilerParameters.TempFiles        = [System.CodeDom.Compiler.TempFileCollection]::new(`$env:TEMP, `$false)
`$CompilerParameters.GenerateInMemory = `$true
`$Signature = @{
	Namespace          = "WinAPI"
	Name               = "QuietHours"
	Language           = "CSharp"
	CompilerParameters = `$CompilerParameters
	MemberDefinition   = @""
[DllImport("ntdll.dll")]
private static extern uint NtQueryWnfStateData(
	ref ulong StateName,
	IntPtr TypeId,
	IntPtr ExplicitScope,
	out uint ChangeStamp,
	out int Buffer,
	ref uint BufferSize
);

// WNF_SHEL_QUIETHOURS_ACTIVE_PROFILE_CHANGED
public static int GetState()
{
	ulong stateName = 0x0D83063EA3BF1C75;
	uint size = sizeof(int);
	uint stamp;
	int state;
	uint status = NtQueryWnfStateData(ref stateName, IntPtr.Zero, IntPtr.Zero, out stamp, out state, ref size);
	return (status == 0) ? state : -1;
}
""@
}

if (-not ("WinAPI.QuietHours" -as [type]))
{
	Add-Type @Signature
}

# Wait until it will be 0. -1 means the state cannot be received
while ([WinAPI.QuietHours]::GetState() -gt 0)
{
	Start-Sleep -Seconds 600
}

# Wait until Windows Update service will stop
(Get-Service -Name wuauserv).WaitForStatus("Stopped", "01:00:00")
Get-ChildItem -Path `$env:SystemRoot\SoftwareDistribution\Download -Recurse -Force | Remove-Item -Recurse -Force
# Remove files which can be removed in a user scope only
Get-ChildItem -Path `$env:SystemRoot\SoftwareDistribution\Download -Recurse | Remove-Item -Recurse

[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null

[xml]`$ToastTemplate = @""
<toast duration="Long">
	<visual>
		<binding template="ToastGeneric">
			<text>$($Localization.SoftwareDistributionTaskNotificationEvent)</text>
		</binding>
	</visual>
	<audio src="ms-winsoundevent:notification.default" />
</toast>
""@

`$ToastXml = [Windows.Data.Xml.Dom.XmlDocument]::New()
`$ToastXml.LoadXml(`$ToastTemplate.OuterXml)

`$ToastMessage = [Windows.UI.Notifications.ToastNotification]::New(`$ToastXML)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("Sophia").Show(`$ToastMessage)
"@

			# Save script in UTF8 with BOM
			if (-not (Test-Path -Path $env:SystemRoot\System32\Tasks\Sophia))
			{
				New-Item -Path $env:SystemRoot\System32\Tasks\Sophia -ItemType Directory -Force
			}
			# Replace here-string double quotes with single ones
			Set-Content -Path "$env:SystemRoot\System32\Tasks\Sophia\SoftwareDistributionTask.ps1" -Value $SoftwareDistributionTaskPS.Replace('@""', '@"').Replace('""@', '"@') -Encoding utf8BOM -Force

			# Create the "SoftwareDistribution" task
			# We use conhost.exe with an undocumented "--headless" argument to suppress console appearing
			$Action     = New-ScheduledTaskAction -Execute conhost.exe -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File $env:SystemRoot\System32\Tasks\Sophia\SoftwareDistributionTask.ps1"
			$Settings   = New-ScheduledTaskSettingsSet -Compatibility Win8 -StartWhenAvailable
			$Principal  = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$env:USERNAME" -LogonType Interactive -RunLevel Highest
			$Trigger    = New-ScheduledTaskTrigger -Daily -DaysInterval 90 -At 9pm
			$Parameters = @{
				TaskName    = "SoftwareDistribution"
				TaskPath    = "Sophia"
				Action      = $Action
				Settings    = $Settings
				Principal   = $Principal
				Trigger     = $Trigger
				Description = ($Localization.SoftwareDistributionTaskDescription -f "$env:SystemRoot\SoftwareDistribution\Download"), ($Localization.ScheduledTaskLoggedInUserNotification -f $env:USERNAME) -join " "
			}
			Register-ScheduledTask @Parameters -Force

			# Set author for scheduled task
			$Task = Get-ScheduledTask -TaskPath "\Sophia\" -TaskName SoftwareDistribution
			$Task.Author = "Team Sophia"
			$Task.Principal.UserId = "$env:COMPUTERNAME\$env:USERNAME"
			$Task | Set-ScheduledTask

			$Global:ScheduledTasks = $true

			Write-Warning -Message ($Localization.SoftwareDistributionTaskCLIDescription -f "$env:SystemRoot\SoftwareDistribution\Download")
			Write-Error -Message ($Localization.SoftwareDistributionTaskCLIDescription -f "$env:SystemRoot\SoftwareDistribution\Download") -ErrorAction SilentlyContinue
		}
		"Delete"
		{
			# Remove files first, otherwise the folder cannot be removed if there are no tasks left in it
			Remove-Item -Path "$env:SystemRoot\System32\Tasks\Sophia\SoftwareDistributionTask.ps1" -Force -ErrorAction Ignore

			# Removing current task
			Unregister-ScheduledTask -TaskPath "\Sophia\" -TaskName SoftwareDistribution -Confirm:$false -ErrorAction Ignore

			# Remove folder in Task Scheduler if there are no tasks left in it
			if (Test-Path -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\Sophia")
			{
				$ScheduleService = New-Object -ComObject Schedule.Service
				$ScheduleService.Connect()

				if ($ScheduleService.GetFolder("Sophia").GetTasks(0).Count -eq 0)
				{
					$ScheduleService.GetFolder("\").DeleteFolder("Sophia", $null)
				}
			}
		}
	}
}

<#
	.SYNOPSIS
	The "Temp" scheduled task for cleaning up the %TEMP% folder

	.PARAMETER Register
	Create the "Temp" scheduled task for cleaning up the %TEMP% folder

	.PARAMETER Delete
	Delete the "Temp" scheduled task for cleaning up the %TEMP% folder

	.EXAMPLE
	TempTask -Register

	.EXAMPLE
	TempTask -Delete

	.NOTES
	Only files older than one day will be deleted. The task runs every 60 days

	.NOTES
	Current user
#>
function TempTask
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Register"
		)]
		[switch]
		$Register,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Delete"
		)]
		[switch]
		$Delete
	)

	Remove-Item -Path "$env:SystemRoot\System32\Tasks\Sophia\TempTask.vbs" -Force -ErrorAction Ignore

	switch ($PSCmdlet.ParameterSetName)
	{
		"Register"
		{
			# Enable notifications
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\PushNotifications -Name ToastEnabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Windows.ActionCenter.SmartOptOut -Name Enable -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Notifications\Settings\Sophia -Name ShowBanner, ShowInActionCenter, Enabled -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\SystemSettings\AccountNotifications -Name EnableAccountNotifications -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer, HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\CurrentVersion\PushNotifications -Name NoToastApplicationNotification -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name DisableNotificationCenter

			if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia))
			{
				New-Item -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Force
			}
			# Register app
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name DisplayName -Value Sophia -PropertyType String -Force
			# Determines whether the app can be seen in Settings where the user can turn notifications on or off
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\AppUserModelId\Sophia -Name ShowInSettings -Value 0 -PropertyType DWord -Force

			$TempTaskPS = @"
# https://github.com/farag2/Sophia-Script-for-Windows
# https://t.me/sophia_chat

# Get Quiet Hours status
`$CompilerParameters                  = [System.CodeDom.Compiler.CompilerParameters]::new("System.dll")
`$CompilerParameters.TempFiles        = [System.CodeDom.Compiler.TempFileCollection]::new(`$env:TEMP, `$false)
`$CompilerParameters.GenerateInMemory = `$true
`$Signature = @{
	Namespace          = "WinAPI"
	Name               = "QuietHours"
	Language           = "CSharp"
	CompilerParameters = `$CompilerParameters
	MemberDefinition   = @""
[DllImport("ntdll.dll")]
private static extern uint NtQueryWnfStateData(
	ref ulong StateName,
	IntPtr TypeId,
	IntPtr ExplicitScope,
	out uint ChangeStamp,
	out int Buffer,
	ref uint BufferSize
);

// WNF_SHEL_QUIETHOURS_ACTIVE_PROFILE_CHANGED
public static int GetState()
{
	ulong stateName = 0x0D83063EA3BF1C75;
	uint size = sizeof(int);
	uint stamp;
	int state;
	uint status = NtQueryWnfStateData(ref stateName, IntPtr.Zero, IntPtr.Zero, out stamp, out state, ref size);
	return (status == 0) ? state : -1;
}
""@
}

if (-not ("WinAPI.QuietHours" -as [type]))
{
	Add-Type @Signature
}

# Wait until it will be 0. -1 means the state cannot be received
while ([WinAPI.QuietHours]::GetState() -gt 0)
{
	Start-Sleep -Seconds 600
}

# Run the task
Get-ChildItem -Path `$env:TEMP -Recurse -Force -ErrorAction Ignore | Where-Object -FilterScript {`$_.CreationTime -lt (Get-Date).AddDays(-1)} | Remove-Item -Recurse -Force -ErrorAction Ignore

# Unnecessary folders to remove
`$Paths = @(
	# Get "C:\`$WinREAgent" path because we need to expand `$env:SystemDrive but not `$WinREAgent
	(-join ("`$env:SystemDrive\", '`$WinREAgent')),
	(-join ("`$env:SystemDrive\", '`$SysReset')),
	(-join ("`$env:SystemDrive\", '`$Windows.~WS')),
	(-join ("`$env:SystemDrive\", '`$GetCurrent')),
	"`$env:SystemDrive\ESD",
	"`$env:SystemDrive\Intel",
	"`$env:SystemDrive\PerfLogs",
	"`$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Temp\*",
	"`$env:LOCALAPPDATA\CrashDumps"
)
Remove-Item -Path `$Paths -Recurse -Force

# C:\WINDOWS\System32\config\systemprofile\AppData\Local with garbage tw-*.tmp files
# https://www.elevenforum.com/t/folder-c-windows-system32-config-systemprofile-app-data-local-running-full-with-empty-folders-after-latest-upgrade-to-25h2.40624/
Get-ChildItem -Path "`$env:SystemRoot\System32\config\systemprofile\AppData\Local\tw-*.tmp" -Force | Remove-Item -Force

[Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType = WindowsRuntime] | Out-Null
[Windows.Data.Xml.Dom.XmlDocument, Windows.Data.Xml.Dom.XmlDocument, ContentType = WindowsRuntime] | Out-Null

[xml]`$ToastTemplate = @""
<toast duration="Long">
	<visual>
		<binding template="ToastGeneric">
			<text>$($Localization.TempTaskNotificationEvent)</text>
		</binding>
	</visual>
	<audio src="ms-winsoundevent:notification.default" />
</toast>
""@

`$ToastXml = [Windows.Data.Xml.Dom.XmlDocument]::New()
`$ToastXml.LoadXml(`$ToastTemplate.OuterXml)

`$ToastMessage = [Windows.UI.Notifications.ToastNotification]::New(`$ToastXML)
[Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("Sophia").Show(`$ToastMessage)
"@

			# Save script in UTF8 with BOM
			if (-not (Test-Path -Path $env:SystemRoot\System32\Tasks\Sophia))
			{
				New-Item -Path $env:SystemRoot\System32\Tasks\Sophia -ItemType Directory -Force
			}
			# Replace here-string double quotes with single ones
			Set-Content -Path "$env:SystemRoot\System32\Tasks\Sophia\TempTask.ps1" -Value $TempTaskPS.Replace('@""', '@"').Replace('""@', '"@') -Encoding utf8BOM -Force

			# Create the "Temp" task
			# We use conhost.exe with an undocumented "--headless" argument to suppress console appearing
			$Action     = New-ScheduledTaskAction -Execute conhost.exe -Argument "--headless powershell.exe -NoProfile -ExecutionPolicy Bypass -File $env:SystemRoot\System32\Tasks\Sophia\TempTask.ps1"
			$Settings   = New-ScheduledTaskSettingsSet -Compatibility Win8 -StartWhenAvailable
			$Principal  = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$env:USERNAME" -LogonType Interactive -RunLevel Highest
			$Trigger    = New-ScheduledTaskTrigger -Daily -DaysInterval 60 -At 9pm
			$Parameters = @{
				TaskName    = "Temp"
				TaskPath    = "Sophia"
				Action      = $Action
				Settings    = $Settings
				Principal   = $Principal
				Trigger     = $Trigger
				Description = ($Localization.TempTaskDescription -f "$((Get-Item -Path $env:TEMP).FullName)"), ($Localization.ScheduledTaskLoggedInUserNotification -f $env:USERNAME) -join " "
			}
			Register-ScheduledTask @Parameters -Force

			# Set author for scheduled task
			$Task = Get-ScheduledTask -TaskPath "\Sophia\" -TaskName Temp
			$Task.Author = "Team Sophia"
			$Task.Principal.UserId = "$env:COMPUTERNAME\$env:USERNAME"
			$Task | Set-ScheduledTask

			$Global:ScheduledTasks = $true

			Write-Warning -Message ($Localization.TempTaskCLIDescription -f "$((Get-Item -Path $env:TEMP).FullName)")
			Write-Error -Message ($Localization.TempTaskCLIDescription -f "$((Get-Item -Path $env:TEMP).FullName)") -ErrorAction SilentlyContinue
		}
		"Delete"
		{
			# Remove files first, otherwise the folder cannot be removed if there are no tasks left in it
			Remove-Item -Path "$env:SystemRoot\System32\Tasks\Sophia\TempTask.ps1" -Force -ErrorAction Ignore

			# Removing current task
			Unregister-ScheduledTask -TaskPath "\Sophia\" -TaskName Temp -Confirm:$false -ErrorAction Ignore

			# Remove folder in Task Scheduler if there are no tasks left in it
			if (Test-Path -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Schedule\TaskCache\Tree\Sophia")
			{
				$ScheduleService = New-Object -ComObject Schedule.Service
				$ScheduleService.Connect()

				if ($ScheduleService.GetFolder("Sophia").GetTasks(0).Count -eq 0)
				{
					$ScheduleService.GetFolder("\").DeleteFolder("Sophia", $null)
				}
			}
		}
	}
}
#endregion Scheduled tasks

#region Microsoft Defender & Security

<#
	.SYNOPSIS
	Microsoft Defender Exploit Guard network protection

	.PARAMETER Enable
	Enable Microsoft Defender Exploit Guard network protection

	.PARAMETER Disable
	Disable Microsoft Defender Exploit Guard network protection

	.EXAMPLE
	NetworkProtection -Enable

	.EXAMPLE
	NetworkProtection -Disable

	.NOTES
	Machine-wide
#>
function NetworkProtection
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not $Global:DefenderDefaultAV)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			Set-MpPreference -EnableNetworkProtection Enabled
		}
		"Disable"
		{
			Set-MpPreference -EnableNetworkProtection Disabled
		}
	}
}

<#
	.SYNOPSIS
	Detection of potentially unwanted applications

	.PARAMETER Enable
	Enable detection of potentially unwanted applications and block them

	.PARAMETER Disable
	Disable detection of potentially unwanted applications

	.EXAMPLE
	PUAppsDetection -Enable

	.EXAMPLE
	PUAppsDetection -Disable

	.NOTES
	Machine-wide
#>
function PUAppsDetection
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not $Global:DefenderDefaultAV)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			Set-MpPreference -PUAProtection Enabled
		}
		"Disable"
		{
			Set-MpPreference -PUAProtection Disabled
		}
	}
}

<#
	.SYNOPSIS
	Sandboxing for Microsoft Defender

	.PARAMETER Enable
	Enable sandboxing for Microsoft Defender

	.PARAMETER Disable
	Disable sandboxing for Microsoft Defender

	.EXAMPLE
	DefenderSandbox -Enable

	.EXAMPLE
	DefenderSandbox -Disable

	.NOTES
	Machine-wide
#>
function DefenderSandbox
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not $Global:DefenderDefaultAV)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			& "$env:SystemRoot\System32\setx.exe" /M MP_FORCE_USE_SANDBOX 1
		}
		"Disable"
		{
			& "$env:SystemRoot\System32\setx.exe" /M MP_FORCE_USE_SANDBOX 0
		}
	}
}

<#
	.SYNOPSIS
	"Process Creation" Event Viewer custom view

	.PARAMETER Enable
	Enable logging of running processes, including their arguments, and PowerShell scripts, and create the custom "Process Creation" view in Event Viewer

	.PARAMETER Disable
	Disable logging of running processes, including their arguments, and PowerShell scripts, and remove the custom "Process Creation" view from Event Viewer

	.EXAMPLE
	EventViewerCustomView -Enable

	.EXAMPLE
	EventViewerCustomView -Disable

	.NOTES
	Machine-wide
#>
function EventViewerCustomView
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Find and close eventvwr.msc by its argument
	$EventvwrProcessID = (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_Process | Where-Object -FilterScript {($_.Name -eq "mmc.exe") -and ($_.CommandLine -match "eventvwr.msc")}).Handle
	if ($EventvwrProcessID)
	{
		Get-Process -Id $EventvwrProcessID | Stop-Process -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Remove the advanced audit policy file of the Local Group Policy: with it every policy refresh turns off all audit subcategories that are not listed there
			Remove-Item -Path "$env:SystemRoot\System32\GroupPolicy\Machine\Microsoft\Windows NT\Audit\audit.csv" -Force -ErrorAction Ignore

			# Enable events auditing generated when a process is created (starts)
			& "$env:SystemRoot\System32\auditpol.exe" /set /subcategory:"{0CCE922B-69AE-11D9-BED3-505054503030}" /success:enable /failure:enable

			# Include command line in process creation events
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit -Name ProcessCreationIncludeCmdLine_Enabled -PropertyType DWord -Value 1 -Force
			Add-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit -Name ProcessCreationIncludeCmdLine_Enabled -Type DWORD -Value 1

			# Enable logging for all Windows PowerShell modules
			if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames))
			{
				New-Item -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames -Force
			}
			New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging -Name EnableModuleLogging -PropertyType DWord -Value 1 -Force
			New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames -Name * -PropertyType String -Value * -Force

			Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging -Name EnableModuleLogging -Type DWORD -Value 1
			Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames -Name * -Type SZ -Value *

			# Enable logging for all PowerShell scripts input to the Windows PowerShell event log
			if (-not (Test-Path -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging))
			{
				New-Item -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Force
			}
			New-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockLogging -PropertyType DWord -Value 1 -Force

			Add-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockLogging -Type DWORD -Value 1

			# Create custom "Process Creation" view in the Event Viewer
			$XML = @"
<ViewerConfig>
	<QueryConfig>
		<QueryNode>
			<Name>$($Localization.EventViewerCustomViewName)</Name>
			<Description>$($Localization.EventViewerCustomViewDescription)</Description>
			<QueryList>
				<Query Id="0">
					<Select Path="Microsoft-Windows-PowerShell/Operational">*[System[(EventID=4103 or EventID=4104)]]</Select>
					<Select Path="Windows PowerShell">*[System[(EventID=400 or EventID=403 or EventID=800)]]</Select>
					<Select Path="Security">*[System[(EventID=4688)]]</Select>
				</Query>
			</QueryList>
		</QueryNode>
	</QueryConfig>
</ViewerConfig>
"@

			if (-not (Test-Path -Path "$env:ProgramData\Microsoft\Event Viewer\Views"))
			{
				New-Item -Path "$env:ProgramData\Microsoft\Event Viewer\Views" -ItemType Directory -Force
			}
			# Save ProcessCreation.xml in UTF-8 with BOM encoding
			Set-Content -Path "$env:ProgramData\Microsoft\Event Viewer\Views\ProcessCreation.xml" -Value $XML -Encoding utf8BOM -NoNewline -Force

			$Global:EventViewerCustomView = $true

			Write-Verbose -Message ($Localization.EventViewerCustomViewNotification -f $Localization.EventViewerCustomViewName) -Verbose
			Write-Error -Message ($Localization.EventViewerCustomViewNotification -f $Localization.EventViewerCustomViewName) -ErrorAction SilentlyContinue
		}
		"Disable"
		{
			# Disable events auditing generated when a process is created (starts)
			& "$env:SystemRoot\System32\auditpol.exe" /set /subcategory:"{0CCE922B-69AE-11D9-BED3-505054503030}" /success:disable /failure:disable

			# Do not include command line in process creation events
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit -Name ProcessCreationIncludeCmdLine_Enabled -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System\Audit -Name ProcessCreationIncludeCmdLine_Enabled

			# Disable logging for all Windows PowerShell modules
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging -Name EnableModuleLogging -Force -ErrorAction Ignore
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames -Name * -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging -Name EnableModuleLogging
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ModuleLogging\ModuleNames -Name *

			# Disable logging for all PowerShell scripts input to the Windows PowerShell event log
			Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockLogging -Force -ErrorAction Ignore
			Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\PowerShell\ScriptBlockLogging -Name EnableScriptBlockLogging

			Remove-Item -Path "$env:ProgramData\Microsoft\Event Viewer\Views\ProcessCreation.xml" -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	Microsoft Defender SmartScreen

	.PARAMETER Enable
	Enable checking of apps and files with Microsoft Defender SmartScreen

	.PARAMETER Disable
	Disable checking of apps and files with Microsoft Defender SmartScreen

	.EXAMPLE
	AppsSmartScreen -Enable

	.EXAMPLE
	AppsSmartScreen -Disable

	.NOTES
	Machine-wide
#>
function AppsSmartScreen
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not $Global:DefenderDefaultAV)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.ThirdPartyAVInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer -Name SmartScreenEnabled -PropertyType String -Value Warn -Force
		}
		"Disable"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Explorer -Name SmartScreenEnabled -PropertyType String -Value Off -Force
		}
	}
}

<#
	.SYNOPSIS
	The Attachment Manager

	.PARAMETER Disable
	Disable the Attachment Manager marking files that have been downloaded from the Internet as unsafe

	.PARAMETER Enable
	Enable the Attachment Manager marking files that have been downloaded from the Internet as unsafe

	.EXAMPLE
	SaveZoneInformation -Disable

	.EXAMPLE
	SaveZoneInformation -Enable

	.NOTES
	Current user
#>
function SaveZoneInformation
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation

	switch ($PSCmdlet.ParameterSetName)
	{
		"Disable"
		{
			if (-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments))
			{
				New-Item -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments -Force
			}
			New-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation -PropertyType DWord -Value 1 -Force

			Add-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation -Type DWORD -Value 1
		}
		"Enable"
		{
			Remove-ItemProperty -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation -Force -ErrorAction Ignore
			Remove-Policy -Scope User -Path Software\Microsoft\Windows\CurrentVersion\Policies\Attachments -Name SaveZoneInformation
		}
	}
}

<#
	.SYNOPSIS
	Configure DNS using DNS-over-HTTPS

	.PARAMETER Cloudflare
	Enable DNS-over-HTTPS using Cloudflare DNS

	.PARAMETER Google
	Enable DNS-over-HTTPS using Google Public DNS

	.PARAMETER Quad9
	Enable DNS-over-HTTPS using Quad9 DNS

	.PARAMETER AdGuard
	Enable DNS-over-HTTPS using AdGuard DNS

	.PARAMETER OpenDNS
	Enable DNS-over-HTTPS using OpenDNS

	.PARAMETER Reset
	Set default ISP's DNS servers

	.EXAMPLE
	DNSoverHTTPS -Cloudflare

	.EXAMPLE
	DNSoverHTTPS -Google

	.EXAMPLE
	DNSoverHTTPS -Quad9

	.EXAMPLE
	DNSoverHTTPS -AdGuard

	.EXAMPLE
	DNSoverHTTPS -OpenDNS

	.EXAMPLE
	DNSoverHTTPS -Reset

	.LINK
	https://learn.microsoft.com/en-us/windows-server/networking/dns/doh-client-support

	.NOTES
	Machine-wide
#>
function DNSoverHTTPS
{
	[CmdletBinding()]
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Cloudflare"
		)]
		[switch]
		$Cloudflare,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Google"
		)]
		[switch]
		$Google,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Quad9"
		)]
		[switch]
		$Quad9,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "AdGuard"
		)]
		[switch]
		$AdGuard,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "OpenDNS"
		)]
		[switch]
		$OpenDNS,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Reset"
		)]
		[switch]
		$Reset
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Name DoHPolicy, DohPolicySetting, DotPolicySetting -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Name DoHPolicy
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Name DohPolicySetting
	Remove-Policy -Scope Computer -Path "SOFTWARE\Policies\Microsoft\Windows NT\DNSClient" -Name DotPolicySetting

	# Get settings of currently used network adapter
	$Adapter = $null
	$Route = Find-NetRoute -RemoteIPAddress "1.1.1.1" -ErrorAction Ignore | Select-Object -First 1
	if ($Route)
	{
		$Adapter = Get-NetAdapter -InterfaceIndex $Route.InterfaceIndex -ErrorAction Ignore
	}

	if (-not $Adapter)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.ActiveNetworkAdapterNotFound, ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.ActiveNetworkAdapterNotFound, ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# Reset DNS servers of the network adapter in use and remove its DNS-over-HTTPS settings
	# Other network adapters keep their DNS servers, so their DNS-over-HTTPS settings are kept too
	$ResetDNS = {
		$Adapter | Set-DnsClientServerAddress -ResetServerAddresses

		Remove-Item -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\*" -Recurse -Force -ErrorAction Ignore
	}

	if ($Reset)
	{
		& $ResetDNS

		Clear-DnsClientCache
		Register-DnsClient

		return
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		# https://developers.cloudflare.com/1.1.1.1/setup/windows/
		"Cloudflare"
		{
			$PrimaryDNS   = "1.1.1.1"
			$SecondaryDNS = "1.0.0.1"
			$Query        = "https://cloudflare-dns.com/dns-query"
		}
		# https://developers.google.com/speed/public-dns/docs/using
		"Google"
		{
			$PrimaryDNS   = "8.8.8.8"
			$SecondaryDNS = "8.8.4.4"
			$Query        = "https://dns.google/dns-query"
		}
		# https://quad9.net/service/service-addresses-and-features/
		"Quad9"
		{
			$PrimaryDNS   = "9.9.9.9"
			$SecondaryDNS = "149.112.112.112"
			$Query        = "https://dns.quad9.net/dns-query"
		}
		# https://adguard-dns.io/public-dns.html
		"AdGuard"
		{
			$PrimaryDNS   = "94.140.14.14"
			$SecondaryDNS = "94.140.14.15"
			$Query        = "https://dns.adguard-dns.com/dns-query"
		}
		# https://www.cisco.com/c/en/us/support/docs/security/umbrella/224705-configure-dns-over-https-doh-with.html
		"OpenDNS"
		{
			$PrimaryDNS   = "208.67.222.222"
			$SecondaryDNS = "208.67.220.220"
			$Query        = "https://doh.umbrella.com/dns-query"
		}
	}

	# Save DNS servers that were set manually: the reset removes them, and they are restored if the DNS-over-HTTPS server isn't responding
	$ManualDNS = @("Tcpip", "Tcpip6") | ForEach-Object -Process {
		$Interface = Get-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\$_\Parameters\Interfaces\$($Adapter.InterfaceGuid)" -Name NameServer -ErrorAction Ignore
		if ($Interface)
		{
			$Interface.NameServer -split "[, ]" | Where-Object -FilterScript {$_}
		}
	}

	# Save DNS-over-HTTPS settings of these DNS servers: the reset removes them too
	$DoHSettings = Get-Item -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\*" -ErrorAction Ignore | ForEach-Object -Process {
		$Server = $_
		$Server.GetValueNames() | ForEach-Object -Process {
			@{
				Path         = $Server.PSPath
				Name         = $_
				PropertyType = $Server.GetValueKind($_)
				Value        = $Server.GetValue($_)
			}
		}
	}

	# Check whether DNS servers that were set manually respond: a network adapter with a static IP address has no DNS servers after the reset
	# The second attempt prevents losing them because of a single lost query
	$ManualDNSResponds = $ManualDNS -and ([WinAPI.DnsClient]::Resolve("dns.msftncsi.com", $Adapter.InterfaceIndex) -or [WinAPI.DnsClient]::Resolve("dns.msftncsi.com", $Adapter.InterfaceIndex))

	# Reset DNS servers first
	& $ResetDNS

	# Check whether default DNS servers respond via the current network adapter
	# If neither they nor DNS servers that were set manually respond, there is no Internet connection: the new DNS servers cannot be checked, and there is nothing to roll back to, so they are set without any check
	$DefaultDNSResponds = [WinAPI.DnsClient]::Resolve("dns.msftncsi.com", $Adapter.InterfaceIndex)

	# Set primary and secondary DNS servers
	$Adapter | Set-DnsClientServerAddress -ServerAddresses $PrimaryDNS, $SecondaryDNS

	# Enable DNS over HTTPS for both servers
	if (-not (Test-Path -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$PrimaryDNS"))
	{
		New-Item -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$PrimaryDNS" -Force
	}
	if (-not (Test-Path -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$SecondaryDNS"))
	{
		New-Item -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$SecondaryDNS" -Force
	}
	New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$PrimaryDNS" -Name DohFlags -PropertyType QWord -Value 2 -Force
	New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$PrimaryDNS" -Name DohTemplate -PropertyType String -Value $Query -Force
	New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$SecondaryDNS" -Name DohFlags -PropertyType QWord -Value 2 -Force
	New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Dnscache\InterfaceSpecificParameters\$($Adapter.InterfaceGuid)\DohInterfaceSettings\Doh\$SecondaryDNS" -Name DohTemplate -PropertyType String -Value $Query -Force

	Clear-DnsClientCache
	Register-DnsClient

	# Default DNS servers or the ones that were set manually responded, so the new ones must respond too
	if ($DefaultDNSResponds -or $ManualDNSResponds)
	{
		$NewDNSResponds = $false

		# The second attempt prevents a rollback because of a single lost query
		foreach ($Attempt in 1..2)
		{
			if ([WinAPI.DnsClient]::Resolve("dns.msftncsi.com", $Adapter.InterfaceIndex))
			{
				$NewDNSResponds = $true

				break
			}
		}

		if (-not $NewDNSResponds)
		{
			# The DNS-over-HTTPS server isn't available, e.g. it was withdrawn from the user's country, so roll back to DNS servers that responded
			& $ResetDNS

			# Restore DNS servers that were set manually if they responded. Otherwise, the default DNS servers remain
			if ($ManualDNSResponds)
			{
				$Adapter | Set-DnsClientServerAddress -ServerAddresses $ManualDNS
			}

			# Their DNS-over-HTTPS settings are restored with them. An adapter that had no DNS servers set manually gets its settings back too
			if ($ManualDNSResponds -or (-not $ManualDNS))
			{
				foreach ($DoHSetting in $DoHSettings)
				{
					if (-not (Test-Path -Path $DoHSetting.Path))
					{
						New-Item -Path $DoHSetting.Path -Force
					}
					New-ItemProperty @DoHSetting -Force
				}
			}

			Clear-DnsClientCache
			Register-DnsClient

			Write-Information -MessageData "" -InformationAction Continue
			Write-Verbose -Message ($Localization.DNSServerNotResponding -f $PSCmdlet.ParameterSetName) -Verbose
			Write-Error -Message ($Localization.DNSServerNotResponding -f $PSCmdlet.ParameterSetName) -ErrorAction SilentlyContinue
		}
	}
}

<#
	.SYNOPSIS
	Local Security Authority protection

	.PARAMETER Enable
	Enable Local Security Authority protection to prevent code injection without UEFI lock

	.PARAMETER Disable
	Disable Local Security Authority protection

	.EXAMPLE
	LocalSecurityAuthority -Enable

	.EXAMPLE
	LocalSecurityAuthority -Disable

	.NOTES
	https://learn.microsoft.com/en-us/windows-server/security/credentials-protection-and-management/configuring-additional-lsa-protection

	.NOTES
	Machine-wide
#>
function LocalSecurityAuthority
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\System -Name RunAsPPL -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\System -Name RunAsPPL

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			# Check whether x86 virtualization is enabled in the firmware
			$VirtualizationEnabled = (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_Processor).VirtualizationFirmwareEnabled -or (Get-CimInstance -Namespace root/CIMV2 -ClassName CIM_ComputerSystem).HypervisorPresent
			if (-not $VirtualizationEnabled)
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.EnableHardwareVT, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.EnableHardwareVT, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}

			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name RunAsPPL -PropertyType DWord -Value 2 -Force
			New-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name RunAsPPLBoot -PropertyType DWord -Value 2 -Force
		}
		"Disable"
		{
			Remove-ItemProperty -Path HKLM:\SYSTEM\CurrentControlSet\Control\Lsa -Name RunAsPPL, RunAsPPLBoot -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The User Account Control (UAC) behavior

	.PARAMETER Never
	Never notify

	.PARAMETER Default
	Notify me only when apps try to make changes to my computer

	.EXAMPLE
	AdminApprovalMode -Never

	.EXAMPLE
	AdminApprovalMode -Default

	.NOTES
	Machine-wide
#>
function AdminApprovalMode
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Never"
		)]
		[switch]
		$Never,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Default"
		)]
		[switch]
		$Default
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name FilterAdministratorToken -Force -ErrorAction Ignore
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name ConsentPromptBehaviorUser -PropertyType DWord -Value 3 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableInstallerDetection -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name ValidateAdminCodeSignatures -PropertyType DWord -Value 0 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableSecureUIAPaths -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableLUA -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name PromptOnSecureDesktop -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableVirtualization -PropertyType DWord -Value 1 -Force
	New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name EnableUIADesktopToggle -PropertyType DWord -Value 1 -Force

	switch ($PSCmdlet.ParameterSetName)
	{
		"Never"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name ConsentPromptBehaviorAdmin -PropertyType DWord -Value 0 -Force
		}
		"Default"
		{
			New-ItemProperty -Path HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System -Name ConsentPromptBehaviorAdmin -PropertyType DWord -Value 5 -Force
		}
	}
}
#endregion Microsoft Defender & Security

#region Context menu

<#
	.SYNOPSIS
	The "Extract all" item in the Windows Installer (.msi) context menu

	.PARAMETER Show
	Show the "Extract all" item in the Windows Installer (.msi) context menu

	.PARAMETER Hide
	Hide the "Extract all" item from the Windows Installer (.msi) context menu

	.EXAMPLE
	MSIExtractContext -Show

	.EXAMPLE
	MSIExtractContext -Hide

	.NOTES
	Machine-wide
#>
function MSIExtractContext
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract\Command))
			{
				New-Item -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract\Command -Force
			}
			$Value = "msiexec.exe /a `"%1`" /qb TARGETDIR=`"%1 extracted`""
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract\Command -Name "(default)" -PropertyType String -Value $Value -Force
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract -Name MUIVerb -PropertyType String -Value "@shell32.dll,-37514" -Force
			New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract -Name Icon -PropertyType String -Value "%SystemRoot%\System32\shell32.dll,-16817" -Force
		}
		"Hide"
		{
			Remove-Item -Path Registry::HKEY_CLASSES_ROOT\Msi.Package\shell\Extract -Recurse -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The "Install" item in the Cabinet (.cab) file context menu

	.PARAMETER Show
	Show the "Install" item in the Cabinet (.cab) file context menu

	.PARAMETER Hide
	Hide the "Install" item from the Cabinet (.cab) file context menu

	.EXAMPLE
	CABInstallContext -Show

	.EXAMPLE
	CABInstallContext -Hide

	.NOTES
	Machine-wide
#>
function CABInstallContext
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide
	)

	switch ($PSCmdlet.ParameterSetName)
	{
		"Show"
		{
			if
			(
				([Microsoft.Win32.Registry]::GetValue("HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.cab\UserChoice", "ProgId", $null) -eq "CABFolder") -or
				(-not (Test-Path -Path HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\FileExts\.cab\UserChoice))
			)
			{
				if (-not (Test-Path -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas\Command))
				{
					New-Item -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas\Command -Force
				}
				New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas\Command -Name "(default)" -PropertyType String -Value "cmd /c DISM.exe /Online /Add-Package /PackagePath:`"%1`" /NoRestart & pause" -Force
				New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas -Name MUIVerb -PropertyType String -Value "@shell32.dll,-10210" -Force
				New-ItemProperty -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas -Name HasLUAShield -PropertyType String -Value "" -Force
			}
			else
			{
				Write-Information -MessageData "" -InformationAction Continue
				Write-Verbose -Message ($Localization.ThirdPartyArchiverInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
				Write-Error -Message ($Localization.ThirdPartyArchiverInstalled, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

				return
			}
		}
		"Hide"
		{
			Remove-Item -Path Registry::HKEY_CLASSES_ROOT\CABFolder\Shell\runas -Recurse -Force -ErrorAction Ignore
		}
	}
}

<#
	.SYNOPSIS
	The "Look for an app in the Microsoft Store" item in the "Open with" dialog

	.PARAMETER Hide
	Hide the "Look for an app in the Microsoft Store" item in the "Open with" dialog

	.PARAMETER Show
	Show the "Look for an app in the Microsoft Store" item in the "Open with" dialog

	.EXAMPLE
	UseStoreOpenWith -Hide

	.EXAMPLE
	UseStoreOpenWith -Show

	.NOTES
	Current user
#>
function UseStoreOpenWith
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Hide"
		)]
		[switch]
		$Hide,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Show"
		)]
		[switch]
		$Show
	)

	# Remove all policies in order to make changes visible in UI
	Remove-ItemProperty -Path HKLM:\SOFTWARE\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith -Force -ErrorAction Ignore
	Remove-Policy -Scope Computer -Path SOFTWARE\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith

	switch ($PSCmdlet.ParameterSetName)
	{
		"Hide"
		{
			if (-not (Test-Path -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer))
			{
				New-Item -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Force
			}
			New-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith -PropertyType DWord -Value 1 -Force

			Add-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith -Type DWORD -Value 1
		}
		"Show"
		{
			Remove-ItemProperty -Path HKCU:\Software\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith -Force -ErrorAction Ignore
			Remove-Policy -Scope User -Path Software\Policies\Microsoft\Windows\Explorer -Name NoUseStoreOpenWith
		}
	}
}

<#
	.SYNOPSIS
	Open Windows Terminal from the context menu as administrator

	.PARAMETER Enable
	Open Windows Terminal from the context menu as administrator by default

	.PARAMETER Disable
	Do not open Windows Terminal from the context menu as administrator by default

	.EXAMPLE
	OpenWindowsTerminalAdminContext -Enable

	.EXAMPLE
	OpenWindowsTerminalAdminContext -Disable

	.NOTES
	Current user
#>
function OpenWindowsTerminalAdminContext
{
	param
	(
		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Enable"
		)]
		[switch]
		$Enable,

		[Parameter(
			Mandatory = $true,
			ParameterSetName = "Disable"
		)]
		[switch]
		$Disable
	)

	if (-not (Get-AppxPackage -Name Microsoft.WindowsTerminal))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.PackageNotInstalled -f "Windows Terminal"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.PackageNotInstalled -f "Windows Terminal"), ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	if (-not (Test-Path -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"))
	{
		Start-Process -FilePath "$((Get-AppxPackage -Name Microsoft.WindowsTerminal).InstallLocation)\wt.exe" -PassThru
		Start-Sleep -Seconds 2

		# A slow first start: the file is waited for a little longer
		$Attempt = 0
		while ((-not (Test-Path -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json")) -and ($Attempt -lt 16))
		{
			Start-Sleep -Milliseconds 500
			$Attempt++
		}

		Stop-Process -Name WindowsTerminal -Force -PassThru
	}

	try
	{
		$Terminal = Get-Content -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" -Encoding utf8 -Raw -Force | ConvertFrom-Json
	}
	catch [System.ArgumentException]
	{
		Invoke-Item -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState"

		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message (($Localization.JSONNotValid -f "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message (($Localization.JSONNotValid -f "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json"), ($Localization.RestartFunction -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# The file was not created or is empty: nothing is written to it
	if ($null -eq $Terminal)
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -Verbose
		Write-Error -Message ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -ErrorAction SilentlyContinue

		return
	}

	# A file written by hand may have no default profile settings. Windows Terminal reads such a file, so they are added to it
	if ($null -eq $Terminal.PSObject.Properties["profiles"])
	{
		$Terminal | Add-Member -MemberType NoteProperty -Name profiles -Value ([PSCustomObject]@{}) -Force
	}
	if (($Terminal.profiles -is [System.Management.Automation.PSCustomObject]) -and ($null -eq $Terminal.profiles.PSObject.Properties["defaults"]))
	{
		$Terminal.profiles | Add-Member -MemberType NoteProperty -Name defaults -Value ([PSCustomObject]@{}) -Force
	}

	switch ($PSCmdlet.ParameterSetName)
	{
		"Enable"
		{
			$Paths = @(
				"HKCU:\Software\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked",
				"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Shell Extensions\Blocked"
			)
			Remove-ItemProperty -Path $Paths -Name "{9F156763-7844-4DC4-B2B1-901F640F5155}" -Force -ErrorAction Ignore

			# Add-Member -Force both creates and overwrites the property
			$Terminal.profiles.defaults | Add-Member -MemberType NoteProperty -Name elevate -Value $true -Force
		}
		"Disable"
		{
			$Terminal.profiles.defaults | Add-Member -MemberType NoteProperty -Name elevate -Value $false -Force
		}
	}

	# Save in UTF-8 with BOM despite JSON must not have the BOM: https://datatracker.ietf.org/doc/html/rfc8259#section-8.1. Otherwise Terminal profile names which contain non-Latin characters will have "?" instead of titles
	ConvertTo-Json -InputObject $Terminal -Depth 100 | Set-Content -Path "$env:LOCALAPPDATA\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json" -Encoding utf8BOM -Force
}
#endregion Context menu

<#
	.SYNOPSIS
	Scan the Windows registry and display all policies (even created manually) in the Local Group Policy Editor snap-in (gpedit.msc)

	.EXAMPLE
	ScanRegistryPolicies

	.NOTES
	https://learn.microsoft.com/previous-versions/windows/desktop/policy/registry-policy-file-format

	.NOTES
	Machine-wide
#>
function ScanRegistryPolicies
{
	if (-not (Test-Path -Path "$env:SystemRoot\System32\gpedit.msc"))
	{
		Write-Information -MessageData "" -InformationAction Continue
		Write-Verbose -Message ($Localization.gpeditNotSupported, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -Verbose
		Write-Error -Message ($Localization.gpeditNotSupported, ($Localization.FunctionSkipped -f $MyInvocation.Line.Trim()) -join " ") -ErrorAction SilentlyContinue

		return
	}

	# Registry values described in ADMX files: scope -> key -> value names. "*" means any value in the key (list)
	# Hashtables are case-insensitive, as the registry
	$ADMXPolicies = @{
		Computer = @{}
		User     = @{}
	}
	$Scopes = @{
		Machine = @("Computer")
		User    = @("User")
		Both    = @("Computer", "User")
	}

	foreach ($ADMX in (Get-ChildItem -Path "$env:SystemRoot\PolicyDefinitions" -File -Filter *.admx -Force))
	{
		[xml]$XML = Get-Content -Path $ADMX.FullName -Raw

		foreach ($Policy in $XML.policyDefinitions.policies.policy)
		{
			# Registry values of the policy
			$Values = @()

			# The policy value itself
			if ($Policy.valueName)
			{
				$Values += @{Key = $Policy.key; Name = $Policy.valueName}
			}

			# <elements>. An element may have its own key
			foreach ($Element in @($Policy.elements.decimal) + @($Policy.elements.text) + @($Policy.elements.multiText) + @($Policy.elements.enum) + @($Policy.elements.boolean))
			{
				if ($Element.valueName)
				{
					$Key = if ($Element.key) {$Element.key} else {$Policy.key}
					$Values += @{Key = $Key; Name = $Element.valueName}
				}
			}

			# List value names are set by the user, so any value in the key belongs to the policy
			foreach ($List in $Policy.elements.list)
			{
				$Key = if ($List.key) {$List.key} else {$Policy.key}
				$Values += @{Key = $Key; Name = "*"}
			}

			# <item> in enabledList, disabledList, and valueList of enum items. They always have their own key
			# .item on an array returns the array indexer, not the child nodes, so enum items are collected in a loop
			$Items = @($Policy.enabledList.item) + @($Policy.disabledList.item)
			foreach ($Enum in $Policy.elements.enum)
			{
				foreach ($EnumItem in $Enum.item)
				{
					$Items += $EnumItem.valueList.item
				}
			}

			foreach ($Item in $Items)
			{
				if ($Item.valueName)
				{
					$Values += @{Key = $Item.key; Name = $Item.valueName}
				}
			}

			foreach ($Scope in $Scopes[$Policy.class])
			{
				foreach ($Value in $Values)
				{
					if (-not $ADMXPolicies[$Scope][$Value.Key])
					{
						$ADMXPolicies[$Scope][$Value.Key] = @{}
					}
					$ADMXPolicies[$Scope][$Value.Key][$Value.Name] = $true
				}
			}
		}
	}

	# Policy roots, and a few ordinary settings that are also set as policies, e.g. by Win32LongPathsSupport
	# Other ordinary settings from ADMX files exist by default, and they would turn into policies
	$Paths = @(
		"HKLM:\SOFTWARE\Policies",
		"HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies",
		"HKLM:\SYSTEM\CurrentControlSet\Policies",
		"HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem",
		"HKCU:\Software\Policies",
		"HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies"
	)

	# Values written by Windows or apps, not by policies
	$Exclusions = @(
		# Windows default
		@{
			Scope = "User"
			Path  = "Software\Microsoft\Windows\CurrentVersion\Policies\Explorer"
			Name  = "NoDriveTypeAutoRun"
			Value = "145"
		},
		# Windows default
		@{
			Scope = "Computer"
			Path  = "SOFTWARE\Policies\Microsoft\Windows\NetworkConnectivityStatusIndicator"
			Name  = "UseGlobalDNS"
			Value = "1"
		},
		# Written by Windows during TPM provisioning
		@{
			Scope = "Computer"
			Path  = "SOFTWARE\Policies\Microsoft\TPM"
			Name  = "OSManagedAuthLevel"
			Value = "5"
		},
		# Windows default
		@{
			Scope = "Computer"
			Path  = "SOFTWARE\Policies\Microsoft\Windows\EnhancedStorageDevices"
			Name  = "TCGSecurityActivationDisabled"
			Value = "0"
		},
		# Windows default
		@{
			Scope = "Computer"
			Path  = "SOFTWARE\Policies\Microsoft\Windows\Network Connections"
			Name  = "NC_PersonalFirewallConfig"
			Value = "0"
		},
		# Microsoft Edge "IE to Edge" browser helper object
		@{
			Scope = "Computer"
			Path  = "SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\Ext\CLSID"
			Name  = "{1FD49718-1D00-4B19-AF5F-070AF6D5D54C}"
			Value = "1"
		},
		# LongPathsEnabled exists by default, and only the turned on policy is taken
		@{
			Scope = "Computer"
			Path  = "SYSTEM\CurrentControlSet\Control\FileSystem"
			Name  = "LongPathsEnabled"
			Value = "0"
		}
	)

	# Root keys themselves and all their subkeys
	$Keys = @(Get-Item -Path $Paths -ErrorAction Ignore) + @(Get-ChildItem -Path $Paths -Recurse -ErrorAction Ignore)

	foreach ($Key in $Keys)
	{
		$Scope = if ($Key.Name -like "HKEY_LOCAL_MACHINE\*")
		{
			"Computer"
		}
		else
		{
			"User"
		}

		# e.g. SOFTWARE\Policies\Microsoft\Windows\DataCollection
		$KeyPath = $Key.Name.Replace("HKEY_LOCAL_MACHINE\", "").Replace("HKEY_CURRENT_USER\", "")

		# Value names described in ADMX files for this key
		$Names = $ADMXPolicies[$Scope][$KeyPath]
		if (-not $Names)
		{
			continue
		}

		foreach ($Item in $Key.Property)
		{
			if (($Item -eq "(default)") -or (-not ($Names[$Item] -or $Names["*"])))
			{
				continue
			}

			# Add-Policy supports only these types
			$Type = switch ($Key.GetValueKind($Item))
			{
				"DWord"
				{
					"DWORD"
				}
				"ExpandString"
				{
					"EXSZ"
				}
				"String"
				{
					"SZ"
				}
			}
			if (-not $Type)
			{
				continue
			}

			# Get-ItemPropertyValue expands environment variables in REG_EXPAND_SZ values, so the raw value is read
			$Value = $Key.GetValue($Item, $null, "DoNotExpandEnvironmentNames")

			# GetValue returns REG_DWORD as Int32, so values higher than 0x7FFFFFFF are negative, e.g. 0xFFFFFFFF is -1
			if (($Type -eq "DWORD") -and ($Value -lt 0))
			{
				$Value += 4294967296
			}

			if ($Exclusions | Where-Object -FilterScript {($_.Scope -eq $Scope) -and ($_.Path -eq $KeyPath) -and ($_.Name -eq $Item) -and ($_.Value -eq "$Value")})
			{
				continue
			}

			Write-Verbose -Message ([string]($Key.Name, "|", $Item, "|", $Value)) -Verbose

			$Parameters = @{
				# e.g. User
				Scope = $Scope
				# e.g. SOFTWARE\Microsoft\Windows\CurrentVersion\Policies
				Path  = $KeyPath
				# e.g. NoUseStoreOpenWith
				Name  = $Item
				# e.g. DWORD
				Type  = $Type
				# e.g. 1
				Value = $Value
			}
			Add-Policy @Parameters
		}
	}
}
