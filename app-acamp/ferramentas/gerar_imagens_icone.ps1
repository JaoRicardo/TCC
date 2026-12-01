# Gera as imagens do ícone e da abertura a partir de assets/imagens/logo-asas.png.
# Rodar de app-acamp/:  powershell -ExecutionPolicy Bypass -File ferramentas/gerar_imagens_icone.ps1
# Depois:               dart run flutter_launcher_icons ; dart run flutter_native_splash:create
#
# - assets/icone/icone.png  - quadrado azul com o logo (ícone dos Androids antigos).
# - assets/icone/frente.png - só o logo, menor e com margem, fundo transparente:
#   o ícone adaptativo e a abertura do Android 12+ recortam a imagem num círculo
#   de 2/3 do tamanho, e as asas precisam caber nele.

Add-Type -AssemblyName System.Drawing

$raiz = Split-Path -Parent $PSScriptRoot
$logo = [System.Drawing.Image]::FromFile((Join-Path $raiz 'assets/imagens/logo-asas.png'))
$pasta = Join-Path $raiz 'assets/icone'
New-Item -ItemType Directory -Force $pasta | Out-Null

function Salvar-Imagem([string]$nome, [int]$tamanho, [double]$escalaDoLogo, $fundo) {
    $imagem = New-Object System.Drawing.Bitmap $tamanho, $tamanho
    $g = [System.Drawing.Graphics]::FromImage($imagem)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    if ($fundo) { $g.Clear($fundo) } else { $g.Clear([System.Drawing.Color]::Transparent) }
    $lado = [int]($tamanho * $escalaDoLogo)
    $inicio = [int](($tamanho - $lado) / 2)
    $g.DrawImage($logo, $inicio, $inicio, $lado, $lado)
    $g.Dispose()
    $imagem.Save((Join-Path $pasta $nome), [System.Drawing.Imaging.ImageFormat]::Png)
    $imagem.Dispose()
}

$azul = [System.Drawing.ColorTranslator]::FromHtml('#1B2F5E')
# O desenho do logo ocupa ~84% da largura do PNG original.
Salvar-Imagem 'icone.png' 1024 0.95 $azul
Salvar-Imagem 'frente.png' 1152 0.667 $null
$logo.Dispose()
Write-Output "Imagens geradas em $pasta"
