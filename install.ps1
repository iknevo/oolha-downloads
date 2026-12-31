# Oolha is now called Enbate7. Its installer takes the place of an installed
# Oolha and keeps the settings, history and models.
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
Invoke-RestMethod -UseBasicParsing https://iknevo.github.io/enbate7/install.ps1 | Invoke-Expression
