for ($i=1; $i -le 10; $i++) {
    $offset = $i * 500
    .\bin\loader.exe -csv ../donnees -limit 500 -offset $offset
    Write-Host "Lot $i chargé"
}