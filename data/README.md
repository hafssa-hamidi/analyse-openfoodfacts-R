# Données

Les fichiers de données ne sont pas versionnés (trop volumineux).

1. Télécharger l'export CSV complet d'Open Food Facts depuis https://world.openfoodfacts.org/data :
   `en.openfoodfacts.org.products.csv.gz`
2. Le placer dans ce dossier.
3. Lancer `R/01_preparation.R` : il crée `brut_filtre.csv` (extraction) puis `produits_clean.csv` (table nettoyée).
4. `R/03_clustering.R` crée `produits_clusters.csv`, utilisé par `R/04_apriori.R`.

Données © les contributeurs d'Open Food Facts, licence Open Database License (ODbL).
