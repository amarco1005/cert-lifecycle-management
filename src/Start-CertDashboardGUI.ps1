#Requires -Version 5.1
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms, Microsoft.VisualBasic

$BaseDir      = "C:\CertManagement"
$LifecyclePs1 = Join-Path $BaseDir "Invoke-CertLifecycle.ps1"
$ConfigPath   = Join-Path $BaseDir "targets.json"
$InventoryCsv = Join-Path $BaseDir "cert_inventory.csv"
$TokenPath    = Join-Path $BaseDir "confluence_token.enc"
$ColOrderJson = Join-Path $BaseDir "column_order.json"
$RequestDir   = Join-Path $BaseDir "requests"
$ExportDir    = Join-Path $BaseDir "exports"
$SettingsPath = Join-Path $BaseDir "gui_settings.json"

foreach ($Dir in @($BaseDir, $RequestDir, $ExportDir)) {
    if (-not (Test-Path $Dir)) { New-Item -Path $Dir -ItemType Directory -Force | Out-Null }
}

$DefaultSettings = [PSCustomObject]@{
    Emails        = @("albertm@al-techblog.com", "amarco114@gmail.com")
    SelectedEmail = "albertm@al-techblog.com"
    PrimaryDomain = "al-techblog.com"
    TargetHost    = ""
    TemplateName  = "WebServer"
}

if (Test-Path $SettingsPath) {
    try {
        $Loaded = Get-Content $SettingsPath -Raw | ConvertFrom-Json
        if (-not $Loaded.Emails) { $Loaded | Add-Member -NotePropertyName Emails -NotePropertyValue $DefaultSettings.Emails -Force }
        foreach ($ReqEmail in @("albertm@al-techblog.com", "amarco114@gmail.com")) {
            if ($Loaded.Emails -notcontains $ReqEmail) { $Loaded.Emails = @($Loaded.Emails) + $ReqEmail }
        }
        $Script:Settings = $Loaded
    } catch { $Script:Settings = $DefaultSettings }
} else {
    $Script:Settings = $DefaultSettings
}

function Save-GuiSettings {
    try { $Script:Settings | ConvertTo-Json -Depth 5 | Set-Content -Path $SettingsPath -Encoding UTF8 } catch {}
}
Save-GuiSettings

function New-Brush([string]$Hex) {
    return (New-Object System.Windows.Media.BrushConverter).ConvertFromString($Hex)
}

function New-Button([string]$Text, [string]$BgHex, [string]$FgHex, [int]$Width = 0) {
    $Btn = New-Object System.Windows.Controls.Button
    $Btn.Content = $Text
    $Btn.Background = New-Brush $BgHex
    $Btn.Foreground = New-Brush $FgHex
    $Btn.FontWeight = "Bold"
    $Btn.Padding = "10,5"
    $Btn.BorderThickness = "0"
    $Btn.Cursor = [System.Windows.Input.Cursors]::Hand
    if ($Width -gt 0) { $Btn.Width = $Width }
    return $Btn
}

function New-Label([string]$Text, [string]$FgHex = "#E2E8F0", [int]$Size = 12, [bool]$Bold = $false) {
    $Lbl = New-Object System.Windows.Controls.TextBlock
    $Lbl.Text = $Text
    $Lbl.Foreground = New-Brush $FgHex
    $Lbl.FontSize = $Size
    if ($Bold) { $Lbl.FontWeight = "Bold" }
    $Lbl.VerticalAlignment = "Center"
    return $Lbl
}

function New-DarkTextBox([string]$DefaultText = "", [int]$Width = 0) {
    $Tb = New-Object System.Windows.Controls.TextBox
    $Tb.Text = $DefaultText
    $Tb.Background = New-Brush "#2B2D38"
    $Tb.Foreground = New-Brush "#FFFFFF"
    $Tb.CaretBrush = New-Brush "#38BDF8"
    $Tb.BorderBrush = New-Brush "#64748B"
    $Tb.BorderThickness = "1"
    $Tb.Height = 26
    $Tb.Padding = "6,2"
    $Tb.VerticalContentAlignment = "Center"
    if ($Width -gt 0) { $Tb.Width = $Width }
    return $Tb
}

function New-VisibleComboBox([int]$Width = 0, [int]$Height = 26, [bool]$Editable = $false) {
    $Cb = New-Object System.Windows.Controls.ComboBox
    $Cb.Height = $Height
    $Cb.IsEditable = $Editable
    $Cb.VerticalContentAlignment = "Center"
    $Cb.Background = New-Brush "#F8FAFC"
    $Cb.Foreground = New-Brush "#0F172A"
    $Cb.BorderBrush = New-Brush "#64748B"
    $Cb.BorderThickness = "1"
    $Cb.FontWeight = "SemiBold"
    if ($Width -gt 0) { $Cb.Width = $Width }

    $ItemStyle = New-Object System.Windows.Style([System.Windows.Controls.ComboBoxItem])
    $ItemStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::BackgroundProperty, (New-Brush "#1E293B"))))
    $ItemStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::ForegroundProperty, (New-Brush "#F8FAFC"))))
    $ItemStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::PaddingProperty, [System.Windows.Thickness]"6,4")))
    $Cb.ItemContainerStyle = $ItemStyle
    return $Cb
}

$Win = New-Object System.Windows.Window
$Win.Title = "Certificate Lifecycle Console"
$Win.Height = 760
$Win.Width = 1240
$Win.MinHeight = 600
$Win.MinWidth = 1000
$Win.WindowStartupLocation = "CenterScreen"
$Win.WindowState = "Maximized"
$Win.Background = New-Brush "#1E1E24"
$Win.FontFamily = New-Object System.Windows.Media.FontFamily("Segoe UI")

$RootGrid = New-Object System.Windows.Controls.Grid
foreach ($H in @("Auto", "Auto", "Auto", "*", "Auto", "32")) {
    $RowDef = New-Object System.Windows.Controls.RowDefinition
    if ($H -eq "*") { $RowDef.Height = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star) }
    elseif ($H -eq "Auto") { $RowDef.Height = [System.Windows.GridLength]::Auto }
    else { $RowDef.Height = New-Object System.Windows.GridLength([double]$H) }
    $RootGrid.RowDefinitions.Add($RowDef)
}
$Win.Content = $RootGrid

# Row 0: Header
$HdrBorder = New-Object System.Windows.Controls.Border
$HdrBorder.Background = New-Brush "#252834"
$HdrBorder.Padding = "14,8"
$HdrBorder.BorderBrush = New-Brush "#334155"
$HdrBorder.BorderThickness = "0,0,0,1"
[System.Windows.Controls.Grid]::SetRow($HdrBorder, 0)
$RootGrid.Children.Add($HdrBorder)

$HdrDock = New-Object System.Windows.Controls.DockPanel
$HdrBorder.Child = $HdrDock

$TitleStack = New-Object System.Windows.Controls.StackPanel
$TitleStack.Children.Add((New-Label "CERTIFICATE LIFECYCLE CONSOLE" "#F8FAFC" 17 $true))
$TitleStack.Children.Add((New-Label "Active Directory CS | Let's Encrypt | KaliBloodHound (/etc/bloodhound/certs) | Confluence Sync | Hex Serial & Thumbprint | Email Alerts" "#94A3B8" 11 $false))
[System.Windows.Controls.DockPanel]::SetDock($TitleStack, "Left")
$HdrDock.Children.Add($TitleStack)

$TopBtnStack = New-Object System.Windows.Controls.StackPanel
$TopBtnStack.Orientation = "Horizontal"
$TopBtnStack.HorizontalAlignment = "Right"
$TopBtnStack.VerticalAlignment = "Center"
$BtnLoadADCS     = New-Button "Load AD CS / CA" "#22C55E" "#052E16"
$BtnPullConfl    = New-Button "Pull Confluence Table" "#F97316" "#FFFFFF"
$BtnPushConfl    = New-Button "Publish to Confluence" "#EA580C" "#FFFFFF"
$BtnManageEmails = New-Button "Email Alerts & Recipients" "#A855F7" "#FFFFFF"
$BtnLoadADCS.Margin = "0,0,8,0"
$BtnPullConfl.Margin = "0,0,8,0"
$BtnPushConfl.Margin = "0,0,8,0"
$TopBtnStack.Children.Add($BtnLoadADCS)
$TopBtnStack.Children.Add($BtnPullConfl)
$TopBtnStack.Children.Add($BtnPushConfl)
$TopBtnStack.Children.Add($BtnManageEmails)
$HdrDock.Children.Add($TopBtnStack)

# Row 1: Parameters Form
$FormBorder = New-Object System.Windows.Controls.Border
$FormBorder.Background = New-Brush "#232530"
$FormBorder.Padding = "14,8"
$FormBorder.BorderBrush = New-Brush "#334155"
$FormBorder.BorderThickness = "0,0,0,1"
[System.Windows.Controls.Grid]::SetRow($FormBorder, 1)
$RootGrid.Children.Add($FormBorder)

$FormGrid = New-Object System.Windows.Controls.Grid
foreach ($W in @("1*", "1*", "1*", "1*", "Auto")) {
    $ColDef = New-Object System.Windows.Controls.ColumnDefinition
    if ($W -eq "Auto") { $ColDef.Width = [System.Windows.GridLength]::Auto }
    else { $ColDef.Width = New-Object System.Windows.GridLength(1, [System.Windows.GridUnitType]::Star) }
    $FormGrid.ColumnDefinitions.Add($ColDef)
}
for ($r = 0; $r -lt 2; $r++) {
    $rd = New-Object System.Windows.Controls.RowDefinition
    $rd.Height = [System.Windows.GridLength]::Auto
    $FormGrid.RowDefinitions.Add($rd)
}
$FormBorder.Child = $FormGrid

function Add-FormField($Grid, $Row, $Col, $LabelText, $Control) {
    $Sp = New-Object System.Windows.Controls.StackPanel
    $Sp.Margin = if ($Row -eq 0) { "0,0,8,6" } else { "0,0,8,0" }
    $Lbl = New-Label $LabelText "#E2E8F0" 11 $false
    $Lbl.Margin = "0,0,0,2"
    $Sp.Children.Add($Lbl)
    $Sp.Children.Add($Control)
    [System.Windows.Controls.Grid]::SetRow($Sp, $Row)
    [System.Windows.Controls.Grid]::SetColumn($Sp, $Col)
    $Grid.Children.Add($Sp)
}

$TxtDomain = New-DarkTextBox "al-techblog.com"
$CmbEmail  = New-VisibleComboBox 0 26 $true

$TxtSANs    = New-DarkTextBox ""
$TxtReqFile = New-DarkTextBox "certdeploy"

$CmbTargetType = New-VisibleComboBox 0 26 $false
$TargetOptions = @(
    "WindowsAD",
    "KaliBloodHound",
    "IIS",
    "LinuxSSH",
    "EmailEncryption",
    "CodeSigning",
    "Active Directory CS",
    "Windows LocalMachine\My",
    "Let's Encrypt (Posh-ACME)",
    "OpenSSL / PEM",
    "PFX / PKCS#12",
    "Java Keystore (JKS)"
)
foreach ($T in $TargetOptions) {
    [void]$CmbTargetType.Items.Add($T)
}
$CmbTargetType.SelectedIndex = 0

$TxtExportFolder = New-DarkTextBox "C:\CertManagement\requests"
$TxtTargetHost   = New-DarkTextBox $(if ($Script:Settings.TargetHost) { $Script:Settings.TargetHost } else { "" })
$TxtTemplate     = New-DarkTextBox "WebServer"

$CmbTargetType.Add_SelectionChanged({
    $SelType = if ($CmbTargetType.SelectedItem) { $CmbTargetType.SelectedItem.ToString() } else { "" }
    if ($SelType -eq "KaliBloodHound") {
        $TxtExportFolder.Text = "/etc/bloodhound/certs"
        if ([string]::IsNullOrWhiteSpace($TxtReqFile.Text)) { $TxtReqFile.Text = "certdeploy" }
    } elseif ($SelType -in @("WindowsAD", "Active Directory CS", "Windows LocalMachine\My")) {
        $TxtExportFolder.Text = "C:\CertManagement\requests"
    }
})

Add-FormField $FormGrid 0 0 "Primary Domain / CN" $TxtDomain
Add-FormField $FormGrid 1 0 "ACME / Notification Email (Dropdown)" $CmbEmail
Add-FormField $FormGrid 0 1 "SANs (comma-separated)" $TxtSANs
Add-FormField $FormGrid 1 1 "Request File (.req / .csr) or SSH User" $TxtReqFile
Add-FormField $FormGrid 0 2 "Target / Keystore Type" $CmbTargetType
Add-FormField $FormGrid 1 2 "Export / Remote Cert Path" $TxtExportFolder
Add-FormField $FormGrid 0 3 "Target Host / CA Server (e.g. DC1\CA or Kali IP)" $TxtTargetHost
Add-FormField $FormGrid 1 3 "AD CS Template Name" $TxtTemplate

$BtnSubmitCSR = New-Button "Add Target / Submit CSR" "#6366F1" "#FFFFFF" 165
$BtnSubmitCSR.Height = 26
$BtnSubmitCSR.VerticalAlignment = "Bottom"
$BtnSubmitCSR.Margin = "0,0,0,6"
[System.Windows.Controls.Grid]::SetRow($BtnSubmitCSR, 0)
[System.Windows.Controls.Grid]::SetColumn($BtnSubmitCSR, 4)
$FormGrid.Children.Add($BtnSubmitCSR)

$BtnBuildLE = New-Button "Build Renew + LE (1/14)" "#0EA5E9" "#FFFFFF" 165
$BtnBuildLE.Height = 26
$BtnBuildLE.VerticalAlignment = "Bottom"
[System.Windows.Controls.Grid]::SetRow($BtnBuildLE, 1)
[System.Windows.Controls.Grid]::SetColumn($BtnBuildLE, 4)
$FormGrid.Children.Add($BtnBuildLE)

# Row 2: Filter Bar, Column Reorder Controls, & Visibility Checkboxes
$FilterBorder = New-Object System.Windows.Controls.Border
$FilterBorder.Background = New-Brush "#1B1D26"
$FilterBorder.Padding = "14,6"
$FilterBorder.BorderBrush = New-Brush "#334155"
$FilterBorder.BorderThickness = "0,0,0,1"
[System.Windows.Controls.Grid]::SetRow($FilterBorder, 2)
$RootGrid.Children.Add($FilterBorder)

$FilterDock = New-Object System.Windows.Controls.DockPanel
$FilterBorder.Child = $FilterDock

$FilterLeft = New-Object System.Windows.Controls.StackPanel
$FilterLeft.Orientation = "Horizontal"
$FilterLeft.VerticalAlignment = "Center"
[System.Windows.Controls.DockPanel]::SetDock($FilterLeft, "Left")
$FilterDock.Children.Add($FilterLeft)

$CmbFilterSource = New-VisibleComboBox 135 25 $false; $CmbFilterSource.Margin = "4,0,8,0"
$CmbFilterStore  = New-VisibleComboBox 115 25 $false; $CmbFilterStore.Margin  = "4,0,8,0"
$CmbFilterStatus = New-VisibleComboBox 105 25 $false; $CmbFilterStatus.Margin = "4,0,8,0"

$TxtSearch = New-DarkTextBox "" 125
$TxtSearch.Height = 25; $TxtSearch.Margin = "4,0,0,0"

$FilterLeft.Children.Add((New-Label "Source:"))
$FilterLeft.Children.Add($CmbFilterSource)
$FilterLeft.Children.Add((New-Label "Store:"))
$FilterLeft.Children.Add($CmbFilterStore)
$FilterLeft.Children.Add((New-Label "Status:"))
$FilterLeft.Children.Add($CmbFilterStatus)
$FilterLeft.Children.Add((New-Label "Search:"))
$FilterLeft.Children.Add($TxtSearch)

$ColToggleWrap = New-Object System.Windows.Controls.WrapPanel
$ColToggleWrap.HorizontalAlignment = "Right"
$ColToggleWrap.VerticalAlignment = "Center"

$CmbMoveCol   = New-VisibleComboBox 110 23 $false; $CmbMoveCol.Margin = "4,0,3,0"; $CmbMoveCol.FontSize = 11
$BtnColLeft   = New-Button "<" "#334155" "#38BDF8"; $BtnColLeft.Padding = "7,1"; $BtnColLeft.Margin = "0,0,2,0"
$BtnColRight  = New-Button ">" "#334155" "#38BDF8"; $BtnColRight.Padding = "7,1"; $BtnColRight.Margin = "0,0,8,0"

$ColToggleWrap.Children.Add((New-Label "Move Col:" "#E2E8F0" 11 $false))
$ColToggleWrap.Children.Add($CmbMoveCol)
$ColToggleWrap.Children.Add($BtnColLeft)
$ColToggleWrap.Children.Add($BtnColRight)
$FilterDock.Children.Add($ColToggleWrap)

# Row 3: Movable-Column Certificate DataGrid
$CertGrid = New-Object System.Windows.Controls.DataGrid
$CertGrid.AutoGenerateColumns = $false
$CertGrid.IsReadOnly = $true
$CertGrid.CanUserReorderColumns = $true
$CertGrid.CanUserResizeColumns = $true
$CertGrid.CanUserSortColumns = $true
$CertGrid.FrozenColumnCount = 0
$CertGrid.SelectionMode = "Single"
$CertGrid.SelectionUnit = "FullRow"
$CertGrid.Background = New-Brush "#16213E"
$CertGrid.Foreground = New-Brush "#F8FAFC"
$CertGrid.RowBackground = New-Brush "#1E293B"
$CertGrid.AlternatingRowBackground = New-Brush "#172033"
$CertGrid.GridLinesVisibility = "Horizontal"
$CertGrid.HorizontalGridLinesBrush = New-Brush "#334155"
$CertGrid.HeadersVisibility = "Column"
$CertGrid.BorderThickness = "0"
$CertGrid.FontSize = 12
[System.Windows.Controls.Grid]::SetRow($CertGrid, 3)
$RootGrid.Children.Add($CertGrid)

$HeaderStyle = New-Object System.Windows.Style([System.Windows.Controls.Primitives.DataGridColumnHeader])
$HeaderStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::BackgroundProperty, (New-Brush "#0F172A"))))
$HeaderStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::ForegroundProperty, (New-Brush "#38BDF8"))))
$HeaderStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::FontWeightProperty, [System.Windows.FontWeights]::Bold)))
$HeaderStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::PaddingProperty, [System.Windows.Thickness]"6,6")))
$HeaderStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.Control]::CursorProperty, [System.Windows.Input.Cursors]::SizeAll)))
$CertGrid.ColumnHeaderStyle = $HeaderStyle

$ColDefs = @(
    @{ Name="Index";        Header="#";                Width=34;  Toggle=$false },
    @{ Name="Created";      Header="Created";          Width=80;  Toggle=$true  },
    @{ Name="Source";       Header="Source";           Width=115; Toggle=$true  },
    @{ Name="Store";        Header="Store";            Width=110; Toggle=$true  },
    @{ Name="KeyStore";     Header="KeyStore";         Width=145; Toggle=$true  },
    @{ Name="Domain";       Header="Domain";           Width=130; Toggle=$true  },
    @{ Name="SANs";         Header="SANs";             Width=115; Toggle=$true  },
    @{ Name="Expires";      Header="Expires";          Width=80;  Toggle=$true  },
    @{ Name="DaysLeft";     Header="DaysLeft";         Width=58;  Toggle=$true  },
    @{ Name="Status";       Header="Status";           Width=78;  Toggle=$true  },
    @{ Name="SerialNumber"; Header="Serial (Hex)";     Width=145; Toggle=$true  },
    @{ Name="Thumbprint";   Header="Thumbprint (Hex)"; Width=0;   Toggle=$true  }
)

$ColorMap = @{
    "Active"  = "#4ADE80"
    "Warning" = "#FACC15"
    "Expired" = "#F87171"
    "Revoked" = "#FB923C"
}

$MonoStyle = New-Object System.Windows.Style([System.Windows.Controls.TextBlock])
$MonoStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.TextBlock]::FontFamilyProperty, (New-Object System.Windows.Media.FontFamily("Consolas")))))
$MonoStyle.Setters.Add((New-Object System.Windows.Setter([System.Windows.Controls.TextBlock]::ForegroundProperty, (New-Brush "#93C5FD"))))

foreach ($Def in $ColDefs) {
    $Col = New-Object System.Windows.Controls.DataGridTextColumn
    $Col.Header = $Def.Header
    $Col.CanUserReorder = $true
    $Col.Binding = New-Object System.Windows.Data.Binding($Def.Name)
    if ($Def.Width -gt 0) {
        $Col.Width = New-Object System.Windows.Controls.DataGridLength($Def.Width)
    } else {
        $Col.Width = New-Object System.Windows.Controls.DataGridLength(1, [System.Windows.Controls.DataGridLengthUnitType]::Star)
    }

    if ($Def.Name -eq "Status") {
        $StatusStyle = New-Object System.Windows.Style([System.Windows.Controls.TextBlock])
        $BoldSetter = New-Object System.Windows.Setter([System.Windows.Controls.TextBlock]::FontWeightProperty, [System.Windows.FontWeights]::Bold)
        $StatusStyle.Setters.Add($BoldSetter)
        foreach ($StatusKey in $ColorMap.Keys) {
            $Trig = New-Object System.Windows.DataTrigger
            $Trig.Binding = New-Object System.Windows.Data.Binding("Status")
            $Trig.Value = $StatusKey
            $BrushObj = New-Brush $ColorMap[$StatusKey]
            $FgSetter = New-Object System.Windows.Setter([System.Windows.Controls.TextBlock]::ForegroundProperty, $BrushObj)
            $Trig.Setters.Add($FgSetter)
            $StatusStyle.Triggers.Add($Trig)
        }
        $Col.ElementStyle = $StatusStyle
    } elseif ($Def.Name -in @("SerialNumber", "Thumbprint")) {
        $Col.ElementStyle = $MonoStyle
    }

    $CertGrid.Columns.Add($Col)
    [void]$CmbMoveCol.Items.Add($Def.Header)

    if ($Def.Toggle) {
        $Chk = New-Object System.Windows.Controls.CheckBox
        $Chk.Content = $Def.Header
        $Chk.IsChecked = $true
        $Chk.Foreground = New-Brush "#F1F5F9"
        $Chk.Background = New-Brush "#F8FAFC"
        $Chk.FontSize = 11
        $Chk.Margin = "0,0,5,0"
        $Chk.Tag = $Col
        $Chk.Add_Checked({ param($s,$e) $s.Tag.Visibility = [System.Windows.Visibility]::Visible })
        $Chk.Add_Unchecked({ param($s,$e) $s.Tag.Visibility = [System.Windows.Visibility]::Collapsed })
        $ColToggleWrap.Children.Add($Chk)
    }
}
if ($CmbMoveCol.Items.Count -gt 1) { $CmbMoveCol.SelectedIndex = 1 }

function Save-ColumnOrder {
    try {
        $Order = $CertGrid.Columns | Sort-Object DisplayIndex | ForEach-Object { $_.Header.ToString() }
        $Order | ConvertTo-Json | Set-Content -Path $ColOrderJson -Encoding UTF8
    } catch {}
}

if (Test-Path $ColOrderJson) {
    try {
        $SavedOrder = Get-Content $ColOrderJson -Raw | ConvertFrom-Json
        for ($idx = 0; $idx -lt $SavedOrder.Count; $idx++) {
            $TargetCol = $CertGrid.Columns | Where-Object { $_.Header.ToString() -eq $SavedOrder[$idx] } | Select-Object -First 1
            if ($TargetCol) { $TargetCol.DisplayIndex = $idx }
        }
    } catch {}
}

$CertGrid.Add_ColumnReordered({ Save-ColumnOrder })

$BtnColLeft.Add_Click({
    if (-not $CmbMoveCol.SelectedItem) { return }
    $ColName = $CmbMoveCol.SelectedItem.ToString()
    $Target = $CertGrid.Columns | Where-Object { $_.Header.ToString() -eq $ColName } | Select-Object -First 1
    if ($Target -and $Target.DisplayIndex -gt 0) {
        $Target.DisplayIndex = $Target.DisplayIndex - 1
        Save-ColumnOrder
    }
})

$BtnColRight.Add_Click({
    if (-not $CmbMoveCol.SelectedItem) { return }
    $ColName = $CmbMoveCol.SelectedItem.ToString()
    $Target = $CertGrid.Columns | Where-Object { $_.Header.ToString() -eq $ColName } | Select-Object -First 1
    if ($Target -and $Target.DisplayIndex -lt ($CertGrid.Columns.Count - 1)) {
        $Target.DisplayIndex = $Target.DisplayIndex + 1
        Save-ColumnOrder
    }
})

# Row 4: Bottom Action Buttons Bar
$ActionBorder = New-Object System.Windows.Controls.Border
$ActionBorder.Background = New-Brush "#232530"
$ActionBorder.Padding = "14,7"
$ActionBorder.BorderBrush = New-Brush "#334155"
$ActionBorder.BorderThickness = "0,1,0,1"
[System.Windows.Controls.Grid]::SetRow($ActionBorder, 4)
$RootGrid.Children.Add($ActionBorder)

$ActionStack = New-Object System.Windows.Controls.StackPanel
$ActionStack.Orientation = "Horizontal"
$ActionBorder.Child = $ActionStack

$BtnRefreshAll     = New-Button "Refresh All Certificates" "#3B82F6" "#FFFFFF"
$BtnExportSelected = New-Button "Export Selected (.cer)" "#10B981" "#052E16"
$BtnSendTestEmail  = New-Button "Send Health Alert Email" "#8B5CF6" "#FFFFFF"
$BtnExportCSV      = New-Button "Export Inventory CSV" "#475569" "#FFFFFF"
foreach ($B in @($BtnRefreshAll, $BtnExportSelected, $BtnSendTestEmail, $BtnExportCSV)) {
    $B.Margin = "0,0,8,0"
    $ActionStack.Children.Add($B)
}

# Row 5: Bottom Health Status Bar
$StatusBorder = New-Object System.Windows.Controls.Border
$StatusBorder.Background = New-Brush "#0F172A"
$StatusBorder.Padding = "14,0"
$StatusBorder.BorderBrush = New-Brush "#334155"
$StatusBorder.BorderThickness = "0,1,0,0"
[System.Windows.Controls.Grid]::SetRow($StatusBorder, 5)
$RootGrid.Children.Add($StatusBorder)

$StatusDock = New-Object System.Windows.Controls.DockPanel
$StatusBorder.Child = $StatusDock

$LblStatusMain = New-Label "Initializing Certificate Lifecycle Console..." "#94A3B8" 12 $false
[System.Windows.Controls.DockPanel]::SetDock($LblStatusMain, "Left")
$StatusDock.Children.Add($LblStatusMain)

$LblStatusCounts = New-Label "Total: 0  |  Active: 0  |  Warning: 0  |  Expired: 0  |  Revoked: 0" "#38BDF8" 12 $true
$LblStatusCounts.HorizontalAlignment = "Right"
$StatusDock.Children.Add($LblStatusCounts)

# Email Dropdown Logic
function Refresh-EmailDropdown {
    $CmbEmail.Items.Clear()
    foreach ($E in ($Script:Settings.Emails | Select-Object -Unique)) {
        [void]$CmbEmail.Items.Add($E)
    }
    if ($Script:Settings.SelectedEmail -and ($CmbEmail.Items -contains $Script:Settings.SelectedEmail)) {
        $CmbEmail.SelectedItem = $Script:Settings.SelectedEmail
    } elseif ($CmbEmail.Items.Count -gt 0) {
        $CmbEmail.SelectedIndex = 0
    }
}
Refresh-EmailDropdown

$CmbEmail.Add_LostFocus({
    $Entered = $CmbEmail.Text.Trim()
    if ($Entered -match '^[^@\s]+@[^@\s]+\.[^@\s]+$') {
        if ($Script:Settings.Emails -notcontains $Entered) {
            $Script:Settings.Emails = @($Script:Settings.Emails) + $Entered
            Refresh-EmailDropdown
        }
        $Script:Settings.SelectedEmail = $Entered
        Save-GuiSettings
    }
})

# ==============================================================================
# COLLECTORS: CONFLUENCE PAGE 12156929, AD CS, KALIBLOODHOUND, POSH-ACME, STORES
# ==============================================================================
$Script:AllCerts = New-Object System.Collections.Generic.List[PSObject]

function Format-HexValue([string]$Val) {
    if (-not $Val) { return "" }
    $Clean = ($Val -replace '[^0-9a-fA-F]', '').ToUpper()
    if (-not $Clean) { return $Val }
    return (($Clean -split '(.{2})' | Where-Object { $_ -ne '' }) -join ':')
}

function Get-CertStatus([datetime]$NotAfter, [datetime]$Now, [bool]$IsRevoked = $false) {
    if ($IsRevoked) { return "Revoked" }
    if ($NotAfter -lt $Now) { return "Expired" }
    $Days = [math]::Round(($NotAfter - $Now).TotalDays)
    if ($Days -le 30) { return "Warning" }
    return "Active"
}

function Get-ConfluenceSyncedCertificates {
    $Results = @()
    try {
        $ConfluenceUrl  = ""
        $PageId         = "12156929"
        $ConfluenceUser = "albertm@al-techblog.com"

        if (Test-Path $LifecyclePs1) {
            $Code = Get-Content $LifecyclePs1 -Raw -ErrorAction SilentlyContinue
            if ($Code -match '\$ConfluenceUrl\s*=\s*"([^"]+)"')  { $ConfluenceUrl  = $Matches[1] }
            if ($Code -match '\$PageId\s*=\s*"(\d+)"')          { $PageId         = $Matches[1] }
            if ($Code -match '\$ConfluenceUser\s*=\s*"([^"]+)"') { $ConfluenceUser = $Matches[1] }
        }

        $Token = ""
        if (Test-Path $TokenPath) {
            $EncStr = (Get-Content $TokenPath -Raw -ErrorAction SilentlyContinue).Trim()
            if ($EncStr) {
                $SecStr = ConvertTo-SecureString $EncStr
                $Bstr   = [System.Runtime.InteropServices.Marshal]::SecureStringToBSTR($SecStr)
                $Token  = [System.Runtime.InteropServices.Marshal]::PtrToStringAuto($Bstr)
                [System.Runtime.InteropServices.Marshal]::ZeroFreeBSTR($Bstr)
            }
        }

        if ($ConfluenceUrl -and $ConfluenceUser -and $Token -and $PageId) {
            $BaseApi = if ($ConfluenceUrl -match '/wiki$') { $ConfluenceUrl } else { "$($ConfluenceUrl.TrimEnd('/'))/wiki" }
            $Pair = "$ConfluenceUser`:$Token"
            $B64  = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes($Pair))
            $Hdrs = @{ Authorization = "Basic $B64"; Accept = "application/json" }
            $Resp = Invoke-RestMethod -Uri "$BaseApi/rest/api/content/$PageId`?expand=body.storage" -Headers $Hdrs -Method Get -TimeoutSec 10
            $Html = $Resp.body.storage.value
            $Rows = [regex]::Matches($Html, '(?s)<tr[^>]*>(.*?)</tr>')
            $Now  = Get-Date
            foreach ($R in $Rows) {
                $Cells = [regex]::Matches($R.Groups[1].Value, '(?s)<td[^>]*>(.*?)</td>') | ForEach-Object {
                    ([regex]::Replace($_.Groups[1].Value, '<[^>]+>', '') -replace '&nbsp;',' ' -replace '&amp;','&').Trim()
                }
                if ($Cells.Count -ge 4) {
                    $Dom = $Cells[0]
                    if (-not $Dom -or $Dom -match '^(Domain|Common Name|Certificate|#)$') { continue }
                    $Src = if ($Cells.Count -ge 2 -and $Cells[1]) { $Cells[1] } else { "Confluence" }
                    $Str = if ($Cells.Count -ge 3 -and $Cells[2]) { $Cells[2] } else { "Confluence" }
                    $Exp = if ($Cells.Count -ge 4) { $Cells[3] } else { "" }
                    $Days = 0
                    if ($Cells.Count -ge 5 -and $Cells[4] -match '(-?\d+)') { $Days = [int]$Matches[1] }
                    $RawSt = if ($Cells.Count -ge 6) { $Cells[5] } else { "" }
                    $St = if ($RawSt -match 'Revok') { "Revoked" }
                          elseif ($RawSt -match 'Expir') { "Expired" }
                          elseif ($RawSt -match 'Warn|Soon|Pend') { "Warning" }
                          elseif ($RawSt -match 'Activ|Health|Valid|OK') { "Active" }
                          elseif ($Days -lt 0) { "Expired" }
                          elseif ($Days -le 30) { "Warning" }
                          else { "Active" }
                    $Ser = if ($Cells.Count -ge 7) { Format-HexValue $Cells[6] } else { "" }
                    $Cre = if ($Cells.Count -ge 8) { $Cells[7] } else { $Now.ToString("yyyy-MM-dd") }

                    $Results += [PSCustomObject]@{
                        Created      = $Cre
                        Source       = $Src
                        Store        = $Str
                        KeyStore     = "Confluence Page $PageId"
                        Domain       = $Dom
                        SANs         = $Dom
                        Expires      = $Exp
                        DaysLeft     = $Days
                        Status       = $St
                        SerialNumber = $Ser
                        Thumbprint   = ""
                        RawCert      = $null
                    }
                }
            }
        }
    } catch {}
    return $Results
}

function Convert-ADCSRow {
    param($Row, $Now)
    $Disp         = $Row["Request Disposition"]
    $NotBeforeStr = ($Row["Certificate Effective Date"] -replace '"','')
    $NotAfterStr  = ($Row["Certificate Expiration Date"] -replace '"','')
    $CN           = ($Row["Issued Common Name"] -replace '"','')
    $Serial       = Format-HexValue ($Row["Serial Number"] -replace '"','')
    $Hash         = Format-HexValue ($Row["Certificate Hash"] -replace '"','')
    $Template     = ($Row["Certificate Template"] -replace '"','')

    [datetime]$NB = $Now
    [datetime]$NA = $Now
    [void][datetime]::TryParse($NotBeforeStr, [ref]$NB)
    [void][datetime]::TryParse($NotAfterStr,  [ref]$NA)

    $Days = [math]::Round(($NA - $Now).TotalDays)
    $IsRevoked = ($Disp -match "21|Revoked")
    $Status = Get-CertStatus -NotAfter $NA -Now $Now -IsRevoked $IsRevoked

    return [PSCustomObject]@{
        Created      = $NB.ToString("yyyy-MM-dd")
        Source       = "AD CS"
        Store        = if ($Template) { $Template } else { "AD CS CA" }
        KeyStore     = "Enterprise CA Database"
        Domain       = if ($CN) { $CN } else { "(Unnamed AD CS Cert)" }
        SANs         = $CN
        Expires      = $NA.ToString("yyyy-MM-dd")
        DaysLeft     = $Days
        Status       = $Status
        SerialNumber = $Serial
        Thumbprint   = $Hash
        RawCert      = $null
    }
}

function Get-ADCSCertificates {
    param([string]$CAHost = "")
    $Results = @()
    $Now = Get-Date
    try {
        $Configs = @()
        if ($CAHost) {
            $Configs += $CAHost
        } else {
            $Dump = & certutil.exe -dump 2>&1 | Out-String
            foreach ($M in [regex]::Matches($Dump, 'Config:\s*"([^"]+)"')) {
                $Configs += $M.Groups[1].Value
            }
            if ($Configs.Count -gt 0 -and -not $TxtTargetHost.Text) {
                $TxtTargetHost.Text = $Configs[0]
            }
        }

        if ($Configs.Count -eq 0) { $Configs = @("") }

        foreach ($Cfg in ($Configs | Select-Object -Unique)) {
            $ArgsList = @("-view", "-out", "RequestID,Request.Disposition,NotBefore,NotAfter,CommonName,SerialNumber,CertificateHash,CertificateTemplate")
            if ($Cfg) { $ArgsList = @("-config", $Cfg) + $ArgsList }
            $Raw = & certutil.exe @ArgsList 2>&1
            if ($LASTEXITCODE -ne 0) { continue }

            $Current = @{}
            foreach ($Line in $Raw) {
                $Trim = $Line.ToString().Trim()
                if ($Trim -match '^Row\s+\d+:') {
                    if ($Current.Count -gt 0) { $Results += Convert-ADCSRow -Row $Current -Now $Now }
                    $Current = @{}
                } elseif ($Trim -match '^([^:]+):\s*(.+)$') {
                    $Current[$Matches[1].Trim()] = $Matches[2].Trim()
                }
            }
            if ($Current.Count -gt 0) { $Results += Convert-ADCSRow -Row $Current -Now $Now }
        }
    } catch {}
    return $Results
}

function Get-AllUnifiedCertificates {
    $Results = @()
    $Now = Get-Date
    $SeenKeys = @{}

    # 1. Confluence Page 12156929
    foreach ($CR in (Get-ConfluenceSyncedCertificates)) {
        $Key = "CONFL_" + $CR.Domain + "_" + $CR.SerialNumber + "_" + $CR.Store
        if (-not $SeenKeys.ContainsKey($Key)) {
            $SeenKeys[$Key] = $true
            $Results += $CR
        }
    }

    # 2. Posh-ACME (Let's Encrypt Prod & Staging)
    foreach ($Root in @("$env:LOCALAPPDATA\Posh-ACME", "C:\Windows\System32\config\systemprofile\AppData\Local\Posh-ACME")) {
        if (Test-Path $Root) {
            Get-ChildItem -Path $Root -Recurse -Filter "cert.cer" -ErrorAction SilentlyContinue | ForEach-Object {
                try {
                    $Cert = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2($_.FullName)
                    if ($SeenKeys.ContainsKey("PA_" + $Cert.Thumbprint)) { return }
                    $SeenKeys["PA_" + $Cert.Thumbprint] = $true

                    $EnvTag = if ($_.FullName -match "LE_STAGE") { "Let's Encrypt (Staging)" } else { "Let's Encrypt (Prod)" }
                    $DaysLeft = [math]::Round(($Cert.NotAfter - $Now).TotalDays)
                    $Status = Get-CertStatus -NotAfter $Cert.NotAfter -Now $Now
                    $CN = ($Cert.Subject -replace '^CN=([^,]+).*','$1')
                    $SanExt = $Cert.Extensions | Where-Object { $_.Oid.FriendlyName -eq "Subject Alternative Name" -or $_.Oid.Value -eq "2.5.29.17" }
                    $SANList = if ($SanExt) { ($SanExt.Format($false) -replace "DNS Name=", "").Trim() } else { $CN }

                    $Results += [PSCustomObject]@{
                        Created      = $Cert.NotBefore.ToString("yyyy-MM-dd")
                        Source       = $EnvTag
                        Store        = "Posh-ACME"
                        KeyStore     = $_.FullName
                        Domain       = $CN
                        SANs         = $SANList
                        Expires      = $Cert.NotAfter.ToString("yyyy-MM-dd")
                        DaysLeft     = $DaysLeft
                        Status       = $Status
                        SerialNumber = (Format-HexValue $Cert.SerialNumber)
                        Thumbprint   = (Format-HexValue $Cert.Thumbprint)
                        RawCert      = $Cert
                    }
                } catch {}
            }
        }
    }

    # 3. Active Directory CS CA Database
    foreach ($ADCert in (Get-ADCSCertificates -CAHost $TxtTargetHost.Text.Trim())) {
        if ($ADCert.SerialNumber -and $SeenKeys.ContainsKey("ADCS_" + $ADCert.SerialNumber)) { continue }
        if ($ADCert.SerialNumber) { $SeenKeys["ADCS_" + $ADCert.SerialNumber] = $true }
        $Results += $ADCert
    }

    # 4. ALL Windows Certificate Stores (My, WebHosting, CA, Root across LocalMachine & CurrentUser)
    foreach ($Loc in @("LocalMachine", "CurrentUser")) {
        foreach ($SName in @("My", "WebHosting", "CA", "Root")) {
            $StorePath = "Cert:\$Loc\$SName"
            if (-not (Test-Path $StorePath)) { continue }
            try {
                Get-ChildItem -Path $StorePath -ErrorAction SilentlyContinue | ForEach-Object {
                    $C = $_
                    $Key = "$Loc\$SName\$($C.Thumbprint)"
                    if ($SeenKeys.ContainsKey($Key)) { return }
                    $SeenKeys[$Key] = $true

                    $DaysLeft = [math]::Round(($C.NotAfter - $Now).TotalDays)
                    $Status = Get-CertStatus -NotAfter $C.NotAfter -Now $Now
                    $Source = if ($C.Issuer -match "Let's Encrypt") { "Let's Encrypt" }
                              elseif ($C.Issuer -match "al-techblog|SubCA|RootCA|-CA" -or $C.Subject -match "al-techblog|CA") { "AD CS" }
                              else { $Loc }
                    $CN = ($C.Subject -replace '^CN=([^,]+).*','$1')
                    if (-not $CN) { $CN = $C.FriendlyName }
                    if (-not $CN) { $CN = $C.Subject }
                    $SanExt = $C.Extensions | Where-Object { $_.Oid.FriendlyName -eq "Subject Alternative Name" -or $_.Oid.Value -eq "2.5.29.17" }
                    $SANList = if ($SanExt) { ($SanExt.Format($false) -replace "DNS Name=", "").Trim() } else { $CN }

                    $Results += [PSCustomObject]@{
                        Created      = $C.NotBefore.ToString("yyyy-MM-dd")
                        Source       = $Source
                        Store        = "$Loc\$SName"
                        KeyStore     = $StorePath
                        Domain       = $CN
                        SANs         = $SANList
                        Expires      = $C.NotAfter.ToString("yyyy-MM-dd")
                        DaysLeft     = $DaysLeft
                        Status       = $Status
                        SerialNumber = (Format-HexValue $C.SerialNumber)
                        Thumbprint   = (Format-HexValue $C.Thumbprint)
                        RawCert      = $C
                    }
                }
            } catch {}
        }
    }

    # 5. C:\CertManagement\targets.json (Includes KaliBloodHound)
    if (Test-Path $ConfigPath) {
        try {
            $Targets = @(Get-Content $ConfigPath -Raw | ConvertFrom-Json)
            foreach ($t in $Targets) {
                if ([string]::IsNullOrWhiteSpace($t.Domain)) { continue }
                $Key = "TGT_" + $t.Domain + "_" + $t.TargetType
                if ($SeenKeys.ContainsKey($Key)) { continue }
                $SeenKeys[$Key] = $true
                $SrcLabel = switch ($t.TargetType) {
                    "KaliBloodHound"  { "KaliBloodHound" }
                    "WindowsAD"       { "AD CS" }
                    "EmailEncryption" { "AD CS" }
                    "CodeSigning"     { "AD CS" }
                    "LinuxSSH"        { "Linux / SSH" }
                    default           { "Let's Encrypt" }
                }
                $RemotePath = if ($t.TargetType -eq "KaliBloodHound" -and -not $t.RemotePath) { "/etc/bloodhound/certs" } elseif ($t.RemotePath) { $t.RemotePath } else { "targets.json" }
                $Results += [PSCustomObject]@{
                    Created      = $Now.ToString("yyyy-MM-dd")
                    Source       = $SrcLabel
                    Store        = if ($t.SiteName) { $t.SiteName } else { $t.TargetType }
                    KeyStore     = $RemotePath
                    Domain       = $t.Domain
                    SANs         = (@($t.Domain) + @($t.SANs) | Select-Object -Unique) -join ", "
                    Expires      = "Target Configured"
                    DaysLeft     = 0
                    Status       = "Warning"
                    SerialNumber = "(Target Entry)"
                    Thumbprint   = ""
                    RawCert      = $null
                }
            }
        } catch {}
    }

    # 6. C:\CertManagement\cert_inventory.csv
    if (Test-Path $InventoryCsv) {
        try {
            Import-Csv -Path $InventoryCsv -ErrorAction SilentlyContinue | ForEach-Object {
                $Dom = if ($_.Domain) { $_.Domain } elseif ($_.CommonName) { $_.CommonName } else { "" }
                if (-not $Dom) { return }
                $Key = "CSV_" + $Dom + "_" + $_.SerialNumber
                if ($SeenKeys.ContainsKey($Key)) { return }
                $SeenKeys[$Key] = $true
                [datetime]$ExpDt = $Now
                if ($_.Expires) { [void][datetime]::TryParse($_.Expires, [ref]$ExpDt) }
                $Days = if ($_.DaysLeft -match '^-?\d+$') { [int]$_.DaysLeft } else { [math]::Round(($ExpDt - $Now).TotalDays) }
                $St = if ($_.Status -in @("Active","Warning","Expired","Revoked")) { $_.Status }
                      elseif ($_.Status -eq "Expiring Soon") { "Warning" }
                      elseif ($_.Status -eq "Healthy") { "Active" }
                      else { Get-CertStatus -NotAfter $ExpDt -Now $Now }
                $Results += [PSCustomObject]@{
                    Created      = if ($_.Created) { $_.Created } else { $Now.ToString("yyyy-MM-dd") }
                    Source       = if ($_.Source) { $_.Source } else { "Inventory CSV" }
                    Store        = if ($_.Store) { $_.Store } else { "cert_inventory.csv" }
                    KeyStore     = if ($_.KeyStore) { $_.KeyStore } else { $InventoryCsv }
                    Domain       = $Dom
                    SANs         = if ($_.SANs) { $_.SANs } else { $Dom }
                    Expires      = $ExpDt.ToString("yyyy-MM-dd")
                    DaysLeft     = $Days
                    Status       = $St
                    SerialNumber = (Format-HexValue $_.SerialNumber)
                    Thumbprint   = (Format-HexValue $_.Thumbprint)
                    RawCert      = $null
                }
            }
        } catch {}
    }

    return $Results
}

function Apply-GridFilter {
    $SrcFilter  = if ($CmbFilterSource.SelectedItem) { $CmbFilterSource.SelectedItem.ToString() } else { "All Items" }
    $StrFilter  = if ($CmbFilterStore.SelectedItem)  { $CmbFilterStore.SelectedItem.ToString() }  else { "All Items" }
    $StatFilter = if ($CmbFilterStatus.SelectedItem) { $CmbFilterStatus.SelectedItem.ToString() } else { "All Items" }
    $SearchTxt  = $TxtSearch.Text.Trim().ToLower()

    $Filtered = $Script:AllCerts | Where-Object {
        ($SrcFilter  -eq "All Items" -or $_.Source -eq $SrcFilter) -and
        ($StrFilter  -eq "All Items" -or $_.Store  -eq $StrFilter) -and
        ($StatFilter -eq "All Items" -or $_.Status -eq $StatFilter) -and
        ([string]::IsNullOrEmpty($SearchTxt) -or
            ($_.Domain -and $_.Domain.ToLower().Contains($SearchTxt)) -or
            ($_.SANs -and $_.SANs.ToLower().Contains($SearchTxt)) -or
            ($_.SerialNumber -and $_.SerialNumber.ToLower().Contains($SearchTxt)) -or
            ($_.Thumbprint -and $_.Thumbprint.ToLower().Contains($SearchTxt)))
    }

    $Indexed = @()
    $i = 1
    foreach ($Row in $Filtered) {
        $Row | Add-Member -NotePropertyName Index -NotePropertyValue $i -Force
        $Indexed += $Row
        $i++
    }
    $CertGrid.ItemsSource = $Indexed

    $Total   = $Indexed.Count
    $Active  = ($Indexed | Where-Object { $_.Status -eq "Active" }).Count
    $Warning = ($Indexed | Where-Object { $_.Status -eq "Warning" }).Count
    $Expired = ($Indexed | Where-Object { $_.Status -eq "Expired" }).Count
    $Revoked = ($Indexed | Where-Object { $_.Status -eq "Revoked" }).Count

    $LblStatusCounts.Text = "Total: $Total  |  Active: $Active  |  Warning: $Warning  |  Expired: $Expired  |  Revoked: $Revoked"
    if (($Expired + $Revoked) -gt 0) {
        $LblStatusCounts.Foreground = New-Brush "#F87171"
    } elseif ($Warning -gt 0) {
        $LblStatusCounts.Foreground = New-Brush "#FACC15"
    } else {
        $LblStatusCounts.Foreground = New-Brush "#4ADE80"
    }
}

function Refresh-AllData {
    $LblStatusMain.Text = "Reading Confluence Table, AD CS, KaliBloodHound Targets, Posh-ACME, and Local Stores..."
    $Script:AllCerts.Clear()

    foreach ($Item in (Get-AllUnifiedCertificates)) { $Script:AllCerts.Add($Item) }

    $Sources  = @("All Items", "AD CS", "KaliBloodHound", "Let's Encrypt (Prod)", "Let's Encrypt (Staging)", "LocalMachine", "CurrentUser") + ($Script:AllCerts | Select-Object -ExpandProperty Source -Unique) | Select-Object -Unique
    $Stores   = @("All Items") + ($Script:AllCerts | Select-Object -ExpandProperty Store -Unique) | Select-Object -Unique
    $Statuses = @("All Items", "Active", "Warning", "Expired", "Revoked")

    $CmbFilterSource.ItemsSource = $Sources;  $CmbFilterSource.SelectedIndex = 0
    $CmbFilterStore.ItemsSource  = $Stores;   $CmbFilterStore.SelectedIndex  = 0
    $CmbFilterStatus.ItemsSource = $Statuses; $CmbFilterStatus.SelectedIndex = 0

    Apply-GridFilter
    $WarnCount = ($Script:AllCerts | Where-Object { $_.Status -in @("Warning","Expired","Revoked") }).Count
    if ($WarnCount -gt 0) {
        $LblStatusMain.Text = "WARNING: $WarnCount certificate(s) require attention. Showing $($Script:AllCerts.Count) total certificates."
        $LblStatusMain.Foreground = New-Brush "#FACC15"
    } else {
        $LblStatusMain.Text = "Loaded $($Script:AllCerts.Count) total certificates at $(Get-Date -Format 'HH:mm:ss')."
        $LblStatusMain.Foreground = New-Brush "#4ADE80"
    }
}

$CmbFilterSource.Add_SelectionChanged({ Apply-GridFilter })
$CmbFilterStore.Add_SelectionChanged({ Apply-GridFilter })
$CmbFilterStatus.Add_SelectionChanged({ Apply-GridFilter })
$TxtSearch.Add_TextChanged({ Apply-GridFilter })

$BtnSubmitCSR.Add_Click({
    $Dom = $TxtDomain.Text.Trim()
    $TType = if ($CmbTargetType.SelectedItem) { $CmbTargetType.SelectedItem.ToString() } else { "WindowsAD" }
    $RPath = $TxtExportFolder.Text.Trim()
    if (-not $Dom) {
        [System.Windows.MessageBox]::Show("Enter a Primary Domain / CN first.", "Add Target", "OK", "Warning") | Out-Null
        return
    }
    $Existing = @()
    if (Test-Path $ConfigPath) {
        try { $Existing = @(Get-Content $ConfigPath -Raw | ConvertFrom-Json) } catch {}
    }
    $NewEntry = [PSCustomObject]@{
        Domain     = $Dom
        TargetType = $TType
        SiteName   = $TType
        RemotePath = $RPath
        Host       = $TxtTargetHost.Text.Trim()
        Template   = $TxtTemplate.Text.Trim()
        SANs       = @($TxtSANs.Text -split "," | ForEach-Object { $_.Trim() } | Where-Object { $_ -ne "" })
    }
    $Existing += $NewEntry
    $Existing | ConvertTo-Json -Depth 5 | Set-Content -Path $ConfigPath -Encoding UTF8
    $LblStatusMain.Text = "Added target '$Dom' ($TType -> $RPath) to targets.json"
    Refresh-AllData
})

$BtnLoadADCS.Add_Click({
    $HostVal = $TxtTargetHost.Text.Trim()
    if ($HostVal) {
        $Script:Settings.TargetHost = $HostVal
        Save-GuiSettings
    }
    Refresh-AllData
})

$BtnPullConfl.Add_Click({ Refresh-AllData })

$BtnPushConfl.Add_Click({
    if (Test-Path $LifecyclePs1) {
        try {
            $LblStatusMain.Text = "Publishing current inventory to Confluence..."
            & $LifecyclePs1 -PublishToConfluence
            Refresh-AllData
            $LblStatusMain.Text = "Confluence updated at $(Get-Date -Format 'HH:mm:ss')."
        } catch {
            [System.Windows.MessageBox]::Show("Confluence publish error: $($_.Exception.Message)", "Publish Error", "OK", "Error") | Out-Null
        }
    }
})

$BtnRefreshAll.Add_Click({ Refresh-AllData })

$BtnManageEmails.Add_Click({
    $NewAddr = [Microsoft.VisualBasic.Interaction]::InputBox(
        "Saved recipients:`n$($Script:Settings.Emails -join "`n")`n`nAdd another email address:",
        "Manage Alert Recipients",
        "amarco114@gmail.com"
    )
    if ($NewAddr -and $NewAddr.Trim() -match '^[^@\s]+@[^@\s]+\.[^@\s]+$') {
        $Clean = $NewAddr.Trim()
        if ($Script:Settings.Emails -notcontains $Clean) {
            $Script:Settings.Emails = @($Script:Settings.Emails) + $Clean
        }
        $Script:Settings.SelectedEmail = $Clean
        Save-GuiSettings
        Refresh-EmailDropdown
        $LblStatusMain.Text = "Saved and selected recipient: $Clean"
    }
})

$BtnExportCSV.Add_Click({
    $CsvPath = Join-Path $ExportDir "CertInventory_$(Get-Date -Format 'yyyyMMdd_HHmmss').csv"
    $CertGrid.ItemsSource | Select-Object Index, Created, Source, Store, KeyStore, Domain, SANs, Expires, DaysLeft, Status, SerialNumber, Thumbprint |
        Export-Csv -Path $CsvPath -NoTypeInformation -Encoding UTF8
    $LblStatusMain.Text = "Exported CSV to $CsvPath"
})

$BtnExportSelected.Add_Click({
    $Sel = $CertGrid.SelectedItem
    if (-not $Sel) {
        [System.Windows.MessageBox]::Show("Select a certificate row first.", "Export Certificate", "OK", "Warning") | Out-Null
        return
    }
    if ($Sel.RawCert) {
        $OutFile = Join-Path $ExportDir "$($Sel.Domain -replace '[^\w\.-]','_').cer"
        Export-Certificate -Cert $Sel.RawCert -FilePath $OutFile -Force | Out-Null
        $LblStatusMain.Text = "Exported certificate to $OutFile"
    } else {
        $LblStatusMain.Text = "Selected cert: $($Sel.Domain) | Serial: $($Sel.SerialNumber) | Thumbprint: $($Sel.Thumbprint)"
    }
})

$Win.Add_ContentRendered({ Refresh-AllData })
[void]$Win.ShowDialog()
