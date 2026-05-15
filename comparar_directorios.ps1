# Función para obtener archivos con hash
function Get-DirectoryFiles {
    param ([string]$Path)

    Write-Host "Analizando: $Path ..." -ForegroundColor Cyan

    Get-ChildItem -Path $Path -Recurse -File | ForEach-Object {
        $relativePath = $_.FullName.Substring($Path.Length)

        try {
            $hash = (Get-FileHash -Path $_.FullName -Algorithm SHA256).Hash
        } catch {
            $hash = $null
        }

        [PSCustomObject]@{
            RutaRelativa = $relativePath
            FullPath = $_.FullName
            Hash = $hash
        }
    }
}

# Pedir rutas
$dir1 = Read-Host "Ingrese la ruta del DIRECTORIO DEL EQUIPO (ORIGEN)"
if (-not (Test-Path $dir1)) { Write-Host "Directorio no válido" -ForegroundColor Red; exit }

$dir2 = Read-Host "Ingrese la ruta de la MEMORIA EXTERNA (DESTINO)"
if (-not (Test-Path $dir2)) { Write-Host "Directorio no válido" -ForegroundColor Red; exit }

# Obtener archivos
$files1 = Get-DirectoryFiles -Path $dir1
$files2 = Get-DirectoryFiles -Path $dir2

# Mapas
$map1 = @{}
$files1 | ForEach-Object { $map1[$_.RutaRelativa] = $_ }

$map2 = @{}
$files2 | ForEach-Object { $map2[$_.RutaRelativa] = $_ }

Write-Host "`n===== DIFERENCIAS DETECTADAS =====" -ForegroundColor Yellow

# Listas para procesar luego
$cambios = @()

foreach ($key in $map1.Keys) {

    if ($map2.ContainsKey($key)) {
        if ($map1[$key].Hash -ne $map2[$key].Hash) {
            Write-Host "MODIFICADO: $key" -ForegroundColor Magenta

            $cambios += [PSCustomObject]@{
                Tipo = "MODIFICADO"
                Ruta = $key
                Origen = $map1[$key].FullPath
            }
        }
    } else {
        Write-Host "NUEVO: $key" -ForegroundColor Cyan

        $cambios += [PSCustomObject]@{
            Tipo = "NUEVO"
            Ruta = $key
            Origen = $map1[$key].FullPath
        }
    }
}

if ($cambios.Count -eq 0) {
    Write-Host "`nNo hay archivos nuevos ni modificados." -ForegroundColor Green
    exit
}

# Confirmación DESPUÉS de ver diferencias
Write-Host "`n===== CONFIRMACION =====" -ForegroundColor Yellow
Write-Host "ORIGEN  (EQUIPO):   $dir1" -ForegroundColor Cyan
Write-Host "DESTINO (MEMORIA):  $dir2" -ForegroundColor Cyan

$confirm = Read-Host "¿Desea copiar estos archivos al DESTINO? (S/N)"

if ($confirm -ne "S" -and $confirm -ne "s") {
    Write-Host "Operación cancelada." -ForegroundColor Red
    exit
}

# Reporte
$reporte = @()
$fecha = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
$reporte += "==== REPORTE DE SINCRONIZACION ===="
$reporte += "Fecha: $fecha"
$reporte += "Origen: $dir1"
$reporte += "Destino: $dir2"
$reporte += ""

Write-Host "`n===== COPIANDO ARCHIVOS =====" -ForegroundColor Yellow

# Copiar archivos
foreach ($item in $cambios) {

    $destinoPath = Join-Path $dir2 $item.Ruta
    $folder = Split-Path $destinoPath

    if (-not (Test-Path $folder)) {
        New-Item -ItemType Directory -Path $folder -Force | Out-Null
    }

    Copy-Item -Path $item.Origen -Destination $destinoPath -Force

    Write-Host "$($item.Tipo): $($item.Ruta) → COPIADO" -ForegroundColor Green
    $reporte += "$($item.Tipo): $($item.Ruta) (copiado)"
}

# Guardar reporte al final
$reportePath = Join-Path $dir2 "reporte_sincronizacion.txt"
$reporte | Out-File -FilePath $reportePath -Encoding UTF8

Write-Host "`nReporte generado en: $reportePath" -ForegroundColor Green
Write-Host "Proceso finalizado." -ForegroundColor Yellow