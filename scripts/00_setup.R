# 00_setup.R
# Installation et chargement de tous les packages du projet

packages <- c(
  "readxl",      # lire le fichier 3ie (.xlsx)
  "tidyverse",   # manipulation de données
  "janitor",     # nettoyage des noms de colonnes
  "writexl",     # exporter en xlsx
  "here"         # gestion des chemins de fichiers
)

installed <- rownames(installed.packages())

for (pkg in packages) {
  if (!pkg %in% installed) {
    install.packages(pkg)
  }
}

lapply(packages, library, character.only = TRUE)

message("Tous les packages sont chargés et prêts.")