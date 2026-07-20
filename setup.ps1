# Source ce fichier :  . .\setup.ps1

$env:KIND_EXPERIMENTAL_PROVIDER = "podman"

Set-Alias kind    "D:\.Cours\M1-Container-et-devops\kind-windows-amd64.exe"
Set-Alias kubectl "D:\.Cours\M1-Container-et-devops\kubectl.exe"
Set-Alias helm "D:\.Cours\M1-Container-et-devops\helm.exe"