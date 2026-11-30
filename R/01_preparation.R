# =============================================================================
# Projet Fouille de données avancée (M2) — Open Food Facts
# Script 01 : collecte, audit qualité et nettoyage des données (Personne 1)
# Entrée  : export Open Food Facts (en.openfoodfacts.org.products.csv.gz)
# Sortie  : produits_clean.csv (une ligne par produit, prête pour P2 et P3)
# =============================================================================

# --- 0. Packages et chemins ---------------------------------------------------
library(data.table)
library(duckdb)

dossier <- "data"   # données locales, non versionnées (voir data/README.md)
fichier_off  <- file.path(dossier, "en.openfoodfacts.org.products.csv.gz")
fichier_brut <- file.path(dossier, "brut_filtre.csv")
fichier_clean <- file.path(dossier, "produits_clean.csv")


# --- 1. Découverte du fichier source ------------------------------------------
# On lit seulement 5 lignes pour connaître les noms exacts des colonnes.
# Résultat : 211 colonnes ; une ligne = un produit.
extrait <- fread(fichier_off, nrows = 5, sep = "\t", quote = "")
dim(extrait)


# --- 2. Extraction : 17 colonnes, produits vendus en France, 4 catégories -----
# Requête SQL avec DuckDB (lit le gros fichier sans le charger en mémoire).
# Lancée une seule fois : ensuite on repart de brut_filtre.csv.
# Résultat : 74 751 produits.
if (!file.exists(fichier_brut)) {
  con <- dbConnect(duckdb())
  requete <- paste0('
    SELECT code, product_name, countries_tags, categories_tags, main_category,
           "energy-kcal_100g", fat_100g, "saturated-fat_100g", sugars_100g,
           salt_100g, fiber_100g, proteins_100g,
           nutriscore_grade, nova_group, additives_n, additives_tags, labels_tags
    FROM read_csv(\'', fichier_off, '\', delim = \'\\t\', quote = \'\',
                  header = true, all_varchar = true, ignore_errors = true)
    WHERE countries_tags LIKE \'%en:france%\'
      AND (categories_tags LIKE \'%en:breakfast-cereals%\'
        OR categories_tags LIKE \'%en:biscuits%\'
        OR categories_tags LIKE \'%en:yogurts%\'
        OR categories_tags LIKE \'%en:salty-snacks%\')
  ')
  brut <- dbGetQuery(con, requete)
  dbDisconnect(con, shutdown = TRUE)
  fwrite(brut, fichier_brut)
}

brut <- fread(fichier_brut)   # fread devine les types (nutriments en num, code en chr)
str(brut)


# --- 3. Audit qualité (on mesure, on ne modifie rien) -------------------------

# 3.1 Doublons sur le code-barres -> résultat : 0
sum(duplicated(brut$code))

# 3.2 Valeurs manquantes : NA (nombres) ET "" (texte vide)
#     -> nutriments 6-8 %, fibres 42 %, nova 39 %, additifs vides 57 %, labels 42 %
round(100 * colSums(is.na(brut) | brut == "", na.rm = TRUE) / nrow(brut), 1)

# 3.3 Manquants cachés du Nutri-Score -> valeurs "unknown" et "not-applicable"
table(brut$nutriscore_grade, useNA = "ifany")

# 3.4 Additifs : additives_n = NA -> inconnu ; additives_n = 0 -> vraiment sans additif
brut[1:10, .(product_name, additives_n, additives_tags)]


# --- 4. Nettoyage --------------------------------------------------------------

# 4.1 Nutri-Score : "unknown", "not-applicable" et "" deviennent NA
#     -> 7 021 produits sans Nutri-Score
brut[nutriscore_grade %in% c("unknown", "not-applicable", ""), nutriscore_grade := NA]
table(brut$nutriscore_grade, useNA = "ifany")

# 4.2 Une catégorie EXACTE par produit
#     Le LIKE '%en:biscuits%' attrapait aussi "en:biscuits-and-cakes" (madeleines, donuts...).
#     On cherche l'élément entier dans la liste : précédé de "début ou virgule",
#     suivi de "virgule ou fin". En cas de double catégorie, la dernière ligne gagne.
brut[, categorie := NA_character_]
brut[grepl("(^|,)en:biscuits(,|$)",          categories_tags), categorie := "biscuits"]
brut[grepl("(^|,)en:breakfast-cereals(,|$)", categories_tags), categorie := "cereales"]
brut[grepl("(^|,)en:yogurts(,|$)",           categories_tags), categorie := "yaourts"]
brut[grepl("(^|,)en:salty-snacks(,|$)",      categories_tags), categorie := "snacks_sales"]
table(brut$categorie, useNA = "ifany")   # -> 20 502 produits sans catégorie exacte

# 4.3 On garde seulement les produits avec une catégorie exacte
#     -> 54 249 produits : biscuits 20 465 (38 %), snacks salés 16 363 (30 %),
#        yaourts 9 839 (18 %), céréales 7 582 (14 %)
brut <- brut[!is.na(categorie)]
nrow(brut)
table(brut$categorie)

# 4.4 Valeurs impossibles -> remplacées par NA (le produit est gardé pour Apriori)
nutriments <- brut[, .(`energy-kcal_100g`, fat_100g, `saturated-fat_100g`,
                       sugars_100g, salt_100g, proteins_100g)]
summary(nutriments)   # avant correction

brut[`energy-kcal_100g` > 900, .N]                            # -> 30
brut[`energy-kcal_100g` > 900, `energy-kcal_100g` := NA]

brut[fat_100g > 100, .N]                                      # -> 2
brut[fat_100g > 100, fat_100g := NA]

brut[sugars_100g > 100, .N]                                   # -> 2
brut[sugars_100g > 100, sugars_100g := NA]

brut[salt_100g > 100, .N]                                     # -> 3
brut[salt_100g > 100, salt_100g := NA]

# 4.5 Cohérence : les graisses saturées ne peuvent pas dépasser les graisses totales
brut[`saturated-fat_100g` > fat_100g, .N]                     # -> à compléter
brut[`saturated-fat_100g` > fat_100g, `saturated-fat_100g` := NA]

summary(brut[, .(`energy-kcal_100g`, fat_100g, `saturated-fat_100g`,
                 sugars_100g, salt_100g, proteins_100g)])     # après correction
# Limite : des valeurs invraisemblables mais possibles restent (ex. sel à 98 g).


# --- 5. Sauvegarde de la table commune -----------------------------------------
fwrite(brut, fichier_clean)
nrow(brut)   # -> 54 249 produits
