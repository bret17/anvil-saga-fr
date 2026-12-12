param(
    [ValidateSet("Install", "Uninstall")]
    [string]$Action = "Install",
    [string]$GameDir = ""
)

$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$PackDir = Split-Path -Parent $ScriptDir
$TsvPath = Join-Path $ScriptDir "traduction_fr.tsv"

function Write-Title($text) {
    Write-Host ""
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host "  $text" -ForegroundColor Cyan
    Write-Host "============================================================" -ForegroundColor Cyan
    Write-Host ""
}

function Test-GameDir($dir) {
    if ([string]::IsNullOrWhiteSpace($dir)) { return $false }
    $res = Join-Path $dir "Anvil Saga_Data\resources.assets"
    return (Test-Path -LiteralPath $res)
}

function Find-AnvilSagaDir {
    $candidates = New-Object System.Collections.Generic.List[string]

    # 1. Dossier courant ou parent (si l'archive a ete extraite dans le dossier du jeu)
    $candidates.Add($PackDir)
    $parent = Split-Path -Parent $PackDir
    if ($parent) { $candidates.Add($parent) }
    $grandParent = if ($parent) { Split-Path -Parent $parent } else { $null }
    if ($grandParent) { $candidates.Add($grandParent) }

    # 2. Registre Steam + libraryfolders.vdf
    $steamPaths = @()
    foreach ($reg in @(
        "HKCU:\Software\Valve\Steam",
        "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam",
        "HKLM:\SOFTWARE\Valve\Steam"
    )) {
        try {
            $props = Get-ItemProperty -Path $reg -ErrorAction SilentlyContinue
            if ($props.SteamPath) { $steamPaths += $props.SteamPath.Replace("/", "\") }
            if ($props.InstallPath) { $steamPaths += $props.InstallPath.Replace("/", "\") }
        } catch {}
    }
    $steamPaths += "C:\Program Files (x86)\Steam"
    $steamPaths += "C:\Program Files\Steam"

    $seenSteam = @{}
    foreach ($sp in $steamPaths) {
        if ([string]::IsNullOrWhiteSpace($sp)) { continue }
        $norm = $sp.TrimEnd("\")
        if ($seenSteam.ContainsKey($norm.ToLower())) { continue }
        $seenSteam[$norm.ToLower()] = $true

        $candidates.Add((Join-Path $norm "steamapps\common\Anvil Saga"))
        $vdf = Join-Path $norm "steamapps\libraryfolders.vdf"
        if (Test-Path -LiteralPath $vdf) {
            try {
                $content = [System.IO.File]::ReadAllText($vdf)
                $matches = [regex]::Matches($content, '"path"\s+"([^"]+)"')
                foreach ($m in $matches) {
                    $lib = $m.Groups[1].Value.Replace("\\", "\")
                    $candidates.Add((Join-Path $lib "steamapps\common\Anvil Saga"))
                }
            } catch {}
        }
    }

    # 3. Lecteurs courants (SteamLibrary / GOG)
    foreach ($drv in @("C", "D", "E", "F", "G")) {
        $candidates.Add("${drv}:\SteamLibrary\steamapps\common\Anvil Saga")
        $candidates.Add("${drv}:\Games\Anvil Saga")
        $candidates.Add("${drv}:\GOG Games\Anvil Saga")
    }

    foreach ($c in $candidates) {
        if (Test-GameDir $c) {
            return (Resolve-Path -LiteralPath $c).Path
        }
    }
    return $null
}

function Select-GameDirDialog {
    try {
        Add-Type -AssemblyName System.Windows.Forms
        $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
        $dlg.Description = "Sélectionnez le dossier d'installation d'Anvil Saga (contenant Anvil Saga.exe)"
        $dlg.ShowNewFolderButton = $false
        if ($dlg.ShowDialog() -eq [System.Windows.Forms.DialogResult]::OK) {
            return $dlg.SelectedPath
        }
    } catch {}
    return $null
}

function Read-UInt32BE([byte[]]$buf, [int]$off) {
    return ([uint32]$buf[$off] -shl 24) -bor ([uint32]$buf[$off+1] -shl 16) -bor ([uint32]$buf[$off+2] -shl 8) -bor ([uint32]$buf[$off+3])
}

function Write-UInt32BE([byte[]]$buf, [int]$off, [uint32]$val) {
    $buf[$off]   = [byte](($val -shr 24) -band 0xFF)
    $buf[$off+1] = [byte](($val -shr 16) -band 0xFF)
    $buf[$off+2] = [byte](($val -shr 8)  -band 0xFF)
    $buf[$off+3] = [byte]($val -band 0xFF)
}

function Read-Int32LE([byte[]]$buf, [int]$off) {
    return [System.BitConverter]::ToInt32($buf, $off)
}

function Read-UInt32LE([byte[]]$buf, [int]$off) {
    return [System.BitConverter]::ToUInt32($buf, $off)
}

function Read-Int64LE([byte[]]$buf, [int]$off) {
    return [System.BitConverter]::ToInt64($buf, $off)
}

function Write-UInt32LE([byte[]]$buf, [int]$off, [uint32]$val) {
    $b = [System.BitConverter]::GetBytes($val)
    [System.Buffer]::BlockCopy($b, 0, $buf, $off, 4)
}

function Copy-StreamRange([System.IO.Stream]$src, [System.IO.Stream]$dst, [long]$count) {
    $buf = New-Object byte[] (4 * 1024 * 1024)
    $rem = $count
    while ($rem -gt 0) {
        $toRead = [int][Math]::Min($buf.Length, $rem)
        $read = $src.Read($buf, 0, $toRead)
        if ($read -le 0) { throw "Fin de fichier inattendue pendant la copie." }
        $dst.Write($buf, 0, $read)
        $rem -= $read
    }
}

Write-Title "Anvil Saga - Patch de Traduction Française (100 %)"

# Verifier si le jeu est en cours d'execution
$running = Get-Process -Name "Anvil Saga" -ErrorAction SilentlyContinue
if ($running) {
    Write-Host "[ERREUR] Anvil Saga est actuellement ouvert !" -ForegroundColor Red
    Write-Host "Veuillez fermer le jeu puis relancer ce script." -ForegroundColor Yellow
    exit 1
}

# Trouver le dossier du jeu
if (-not (Test-GameDir $GameDir)) {
    if (-not [string]::IsNullOrWhiteSpace($GameDir)) {
        Write-Host "[ERREUR] Dossier invalide : $GameDir" -ForegroundColor Red
        exit 1
    }
    Write-Host "Recherche automatique d'Anvil Saga..." -ForegroundColor Gray
    $GameDir = Find-AnvilSagaDir
    if (-not $GameDir) {
        Write-Host "Dossier non trouvé automatiquement. Veuillez le sélectionner dans la fenêtre..." -ForegroundColor Yellow
        $GameDir = Select-GameDirDialog
    }
    if (-not (Test-GameDir $GameDir)) {
        Write-Host "[ERREUR] Impossible de trouver 'Anvil Saga_Data\resources.assets'." -ForegroundColor Red
        Write-Host "Vérifiez que vous avez bien sélectionné le dossier principal d'Anvil Saga." -ForegroundColor Yellow
        exit 1
    }
}

Write-Host "Jeu détecté : $GameDir" -ForegroundColor Green

$ResPath = Join-Path $GameDir "Anvil Saga_Data\resources.assets"
$BakPath = "$ResPath.bak"
$TmpPath = "$ResPath.tmp"

if ($Action -eq "Uninstall") {
    if (-not (Test-Path -LiteralPath $BakPath)) {
        Write-Host "[INFO] Aucune sauvegarde trouvée ($BakPath)." -ForegroundColor Yellow
        Write-Host "Si besoin, utilisez 'Vérifier l'intégrité des fichiers du jeu' dans Steam." -ForegroundColor Yellow
        exit 1
    }
    Write-Host "Restauration de la sauvegarde originale..." -ForegroundColor Cyan
    Copy-Item -LiteralPath $BakPath -Destination $ResPath -Force
    Write-Host ""
    Write-Host "[OK] Anvil Saga a été restauré dans sa version originale !" -ForegroundColor Green
    exit 0
}

# --- INSTALLATION ---
if (-not (Test-Path -LiteralPath $TsvPath)) {
    Write-Host "[ERREUR] Fichier de traduction introuvable : $TsvPath" -ForegroundColor Red
    exit 1
}

# 1. Charger les traductions francaises depuis traduction_fr.tsv
Write-Host "Chargement de la traduction française..." -ForegroundColor Cyan
$frByLineKey = @{}
$frByKey = @{}
$tsvLines = [System.IO.File]::ReadAllLines($TsvPath, [System.Text.Encoding]::UTF8)
for ($i = 1; $i -lt $tsvLines.Length; $i++) {
    $line = $tsvLines[$i]
    if ([string]::IsNullOrWhiteSpace($line)) { continue }
    $parts = $line.Split("`t")
    if ($parts.Length -lt 3) { continue }
    $ln = $parts[0].Trim()
    $key = $parts[1]
    $fr = $parts[2].Trim()
    if ([string]::IsNullOrEmpty($fr)) { continue }
    $frByLineKey["$ln|$key"] = $fr
    if (-not $frByKey.ContainsKey($key)) {
        $frByKey[$key] = $fr
    }
}
Write-Host "  -> $($frByLineKey.Count) lignes françaises chargées." -ForegroundColor Gray

# 2. Creer la sauvegarde initiale si absente
if (-not (Test-Path -LiteralPath $BakPath)) {
    Write-Host "Création de la sauvegarde originale (resources.assets.bak)..." -ForegroundColor Cyan
    Copy-Item -LiteralPath $ResPath -Destination $BakPath -Force
} else {
    Write-Host "Sauvegarde existante détectée : patch appliqué proprement depuis resources.assets.bak." -ForegroundColor Gray
}

# 3. Lire l'en-tete et la table des objets Unity (format v20)
Write-Host "Analyse de resources.assets..." -ForegroundColor Cyan
$fsIn = [System.IO.File]::OpenRead($BakPath)
try {
    $hdr16 = New-Object byte[] 16
    [void]$fsIn.Read($hdr16, 0, 16)
    $metaSize = Read-UInt32BE $hdr16 0
    $fileSize = Read-UInt32BE $hdr16 4
    $version  = Read-UInt32BE $hdr16 8
    $dataOff  = Read-UInt32BE $hdr16 12

    if ($version -ne 20) {
        throw "Version de fichier Unity non prise en charge ($version, attendu : 20)."
    }

    # Lire tout le bloc metadata [0 .. dataOff)
    $fsIn.Position = 0
    $metaBuf = New-Object byte[] $dataOff
    $readMeta = $fsIn.Read($metaBuf, 0, [int]$dataOff)
    if ($readMeta -ne [int]$dataOff) { throw "Impossible de lire l'en-tête metadata." }

    $endian = $metaBuf[16]
    if ($endian -ne 0) { throw "Fichier big-endian non pris en charge." }

    $pos = 20
    while ($metaBuf[$pos] -ne 0) { $pos++ }
    $pos += 1 # null terminator unity_version
    $pos += 4 # target_platform
    $ett = ($metaBuf[$pos] -ne 0)
    $pos += 1

    $typeCount = Read-Int32LE $metaBuf $pos; $pos += 4
    $typeClasses = New-Object int[] $typeCount
    for ($t = 0; $t -lt $typeCount; $t++) {
        $cid = Read-Int32LE $metaBuf $pos
        $typeClasses[$t] = $cid
        $pos += 7 # class_id(4) + is_stripped(1) + script_type_index(2)
        if ($cid -eq 114) { $pos += 16 }
        $pos += 16
        if ($ett) {
            $nc = Read-Int32LE $metaBuf $pos
            $sb = Read-Int32LE $metaBuf ($pos + 4)
            $pos += 8 + ($nc * 24) + $sb
        }
    }

    $objCount = Read-Int32LE $metaBuf $pos; $pos += 4
    $objMpos   = New-Object int[] $objCount
    $objPid    = New-Object long[] $objCount
    $objBstart = New-Object uint32[] $objCount
    $objBsize  = New-Object uint32[] $objCount

    $targetIdx = -1
    $textAssetIndices = New-Object System.Collections.Generic.List[int]

    for ($i = 0; $i -lt $objCount; $i++) {
        $rem = $pos % 4
        if ($rem -ne 0) { $pos += 4 - $rem }
        $objMpos[$i]   = $pos
        $pathId = Read-Int64LE  $metaBuf $pos
        $bs  = Read-UInt32LE $metaBuf ($pos + 8)
        $bsz = Read-UInt32LE $metaBuf ($pos + 12)
        $tid = Read-Int32LE  $metaBuf ($pos + 16)
        $objPid[$i]    = $pathId
        $objBstart[$i] = $bs
        $objBsize[$i]  = $bsz
        $pos += 20

        if ($typeClasses[$tid] -eq 49) {
            $textAssetIndices.Add($i)
            if ($pathId -eq 6596) { $targetIdx = $i }
        }
    }

    # Verifier que l'objet cible s'appelle bien "Locale" (sinon chercher parmi les TextAssets)
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    function Get-TextAssetName([System.IO.FileStream]$s, [long]$absOff) {
        $s.Position = $absOff
        $lb = New-Object byte[] 4
        [void]$s.Read($lb, 0, 4)
        $nl = [System.BitConverter]::ToInt32($lb, 0)
        if ($nl -le 0 -or $nl -gt 256) { return "" }
        $nb = New-Object byte[] $nl
        [void]$s.Read($nb, 0, $nl)
        return $utf8NoBom.GetString($nb)
    }

    if ($targetIdx -lt 0 -or (Get-TextAssetName $fsIn ([long]$dataOff + [long]$objBstart[$targetIdx])) -ne "Locale") {
        $targetIdx = -1
        foreach ($idxCandidate in $textAssetIndices) {
            if ((Get-TextAssetName $fsIn ([long]$dataOff + [long]$objBstart[$idxCandidate])) -eq "Locale") {
                $targetIdx = $idxCandidate
                break
            }
        }
    }
    if ($targetIdx -lt 0) {
        throw "TextAsset 'Locale' introuvable dans resources.assets."
    }

    $tBstart = [long]$objBstart[$targetIdx]
    $tMpos   = $objMpos[$targetIdx]

    # Trouver l'offset du prochain objet dans la zone de donnees
    $oldNextBstart = [long]::MaxValue
    for ($i = 0; $i -lt $objCount; $i++) {
        $bs = [long]$objBstart[$i]
        if ($bs -gt $tBstart -and $bs -lt $oldNextBstart) {
            $oldNextBstart = $bs
        }
    }
    $oldSpan = $oldNextBstart - $tBstart

    # Lire le contenu actuel de Locale
    $fsIn.Position = [long]$dataOff + $tBstart
    $lb = New-Object byte[] 4
    [void]$fsIn.Read($lb, 0, 4)
    $nlen = [System.BitConverter]::ToInt32($lb, 0)
    $npad = (4 - ($nlen % 4)) % 4
    $fsIn.Position += $nlen + $npad
    [void]$fsIn.Read($lb, 0, 4)
    $slen = [System.BitConverter]::ToInt32($lb, 0)
    $origLocaleBytes = New-Object byte[] $slen
    [void]$fsIn.Read($origLocaleBytes, 0, $slen)
    $origLocaleText = $utf8NoBom.GetString($origLocaleBytes)

    # Remplacer la colonne Russe (index 2) par le Francais (avec repli Anglais si ligne absente)
    Write-Host "Application de la traduction sur le créneau langue n°2 (Русский -> Français)..." -ForegroundColor Cyan
    $splitRe = New-Object System.Text.RegularExpressions.Regex('_(?=(?:[^"]*"[^"]*")*(?![^"]*"))', [System.Text.RegularExpressions.RegexOptions]::Compiled)
    $origLines = $origLocaleText.Split([char]10)
    $sbOut = New-Object System.Text.StringBuilder($origLocaleText.Length)
    $applied = 0

    for ($i = 0; $i -lt $origLines.Length; $i++) {
        $lnNum = $i + 1
        $cols = $splitRe.Split($origLines[$i])
        if ($cols.Length -eq 7) {
            $k = $cols[0]
            $fr = $null
            if ($frByLineKey.ContainsKey("$lnNum|$k")) {
                $fr = $frByLineKey["$lnNum|$k"]
            } elseif ($frByKey.ContainsKey($k)) {
                $fr = $frByKey[$k]
            }

            if ($null -ne $fr) {
                if ($fr.Contains("_") -and -not ($fr.StartsWith('"') -and $fr.EndsWith('"'))) {
                    $fr = '"' + $fr.Replace('"', "'") + '"'
                }
                $cols[2] = $fr
                $applied++
            } else {
                $cols[2] = $cols[1]
            }
            if ($i -gt 0) { [void]$sbOut.Append([char]10) }
            [void]$sbOut.Append([string]::Join("_", $cols))
        } else {
            if ($i -gt 0) { [void]$sbOut.Append([char]10) }
            [void]$sbOut.Append($origLines[$i])
        }
    }

    $newLocaleBytes = $utf8NoBom.GetBytes($sbOut.ToString())
    Write-Host "  -> $applied / $($origLines.Length) lignes traduites appliquées." -ForegroundColor Gray

    # Construire le nouveau bloc TextAsset (aligne sur 4 octets) + padding 8 octets jusqu'a l'objet suivant
    $nameBytes = $utf8NoBom.GetBytes("Locale")
    $bodyLen = 4 + $newLocaleBytes.Length
    $alignPad = (4 - ($bodyLen % 4)) % 4
    $newBsize = 4 + $nameBytes.Length + 2 + $bodyLen + $alignPad
    $newSpan = ($newBsize + 7) -band (-bnot 7)
    $tailPad = $newSpan - $newBsize
    $delta = [long]$newSpan - $oldSpan

    # Mettre a jour la table des objets et file_size dans metaBuf
    Write-UInt32LE $metaBuf ($tMpos + 12) ([uint32]$newBsize)
    if ($delta -ne 0) {
        for ($i = 0; $i -lt $objCount; $i++) {
            $bs = [long]$objBstart[$i]
            if ($bs -gt $tBstart) {
                Write-UInt32LE $metaBuf ($objMpos[$i] + 8) ([uint32]($bs + $delta))
            }
        }
    }
    $newFileSize = [long]$fileSize + $delta
    Write-UInt32BE $metaBuf 4 ([uint32]$newFileSize)

    # Ecrire le fichier temporaire par flux
    Write-Host "Écriture de resources.assets..." -ForegroundColor Cyan
    $fsOut = [System.IO.File]::Create($TmpPath)
    try {
        # 1. En-tete + metadata mis a jour
        $fsOut.Write($metaBuf, 0, $metaBuf.Length)

        # 2. Donnees avant Locale
        $fsIn.Position = [long]$dataOff
        if ($tBstart -gt 0) {
            Copy-StreamRange $fsIn $fsOut $tBstart
        }

        # 3. Nouveau TextAsset Locale + alignement 4 octets + padding 8 octets
        $bNlen = [System.BitConverter]::GetBytes([int]$nameBytes.Length)
        $fsOut.Write($bNlen, 0, 4)
        $fsOut.Write($nameBytes, 0, $nameBytes.Length)
        $fsOut.Write(@([byte]0, [byte]0), 0, 2)
        $bSlen = [System.BitConverter]::GetBytes([int]$newLocaleBytes.Length)
        $fsOut.Write($bSlen, 0, 4)
        $fsOut.Write($newLocaleBytes, 0, $newLocaleBytes.Length)
        $totalZero = $alignPad + $tailPad
        if ($totalZero -gt 0) {
            $zeros = New-Object byte[] $totalZero
            $fsOut.Write($zeros, 0, $totalZero)
        }

        # 4. Donnees apres Locale
        $absOldEnd = [long]$dataOff + $oldNextBstart
        $fsIn.Position = $absOldEnd
        $remaining = $fsIn.Length - $absOldEnd
        if ($remaining -gt 0) {
            Copy-StreamRange $fsIn $fsOut $remaining
        }
    } finally {
        $fsOut.Dispose()
    }
} finally {
    $fsIn.Dispose()
}

# Verifier la taille finale avant remplacement atomique
$tmpLen = (Get-Item -LiteralPath $TmpPath).Length
if ($tmpLen -ne $newFileSize) {
    Remove-Item -LiteralPath $TmpPath -Force -ErrorAction SilentlyContinue
    throw "Taille finale incohérente ($tmpLen != $newFileSize). Installation annulée."
}

Move-Item -LiteralPath $TmpPath -Destination $ResPath -Force

Write-Host ""
Write-Host "============================================================" -ForegroundColor Green
Write-Host "  INSTALLATION RÉUSSIE !" -ForegroundColor Green
Write-Host "============================================================" -ForegroundColor Green
Write-Host ""
Write-Host "Pour activer le français dans Anvil Saga :" -ForegroundColor White
Write-Host "  1. Lancez le jeu." -ForegroundColor White
Write-Host "  2. Allez dans Settings -> Language." -ForegroundColor White
Write-Host "  3. Choisissez la 2e langue : Русский." -ForegroundColor Yellow
Write-Host "     (Le français remplace ce créneau afin de garder tous les portraits intacts.)" -ForegroundColor Gray
Write-Host ""
Write-Host "Pour désinstaller à tout moment, lancez Desinstaller_Traduction_FR.bat." -ForegroundColor Gray
