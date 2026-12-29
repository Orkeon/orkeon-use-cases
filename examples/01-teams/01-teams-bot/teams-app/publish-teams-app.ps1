# Publishes the Teams app package to your own organisation.
#
# not tested by the assistant: this file was written from the commands of step 15 and never run.
#
# Usage:
#   .\publish-teams-app.ps1 -Package "C:\path\to\orkeon-host.zip"
#
# The module that carries Connect-MicrosoftTeams must be installed first, on Windows, once:
#   Install-Module -Name MicrosoftTeams -Scope CurrentUser
# Connect-MicrosoftTeams opens a browser and asks for your password and a six-digit code:
# chain password -> code -> button without pausing, or the code expires.

param(
    [Parameter(Mandatory = $true)]
    [string]$Package,

    # Only for an update: the catalogue id that Get-TeamsApp prints.
    [string]$CatalogueId
)

Connect-MicrosoftTeams

if ($CatalogueId) {
    Set-TeamsApp -Id $CatalogueId -Path $Package
} else {
    New-TeamsApp -DistributionMethod Organization -Path $Package
}

Get-TeamsApp -DistributionMethod Organization
