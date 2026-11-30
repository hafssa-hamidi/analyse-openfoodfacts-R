# =============================================================================
# Projet Fouille de données avancée (M2) — Open Food Facts
# Script 04 : règles d'association (Apriori, cours 05)
# Question 2 : « Peut-on reconnaître un produit ultra-transformé en lisant ses additifs ? »
# + lien avec la question 1 (familles nutritionnelles du script 03)
# Entrées : produits_clean.csv (script 01), produits_clusters.csv (script 03)
# Sorties : regles_nova4.csv, regles_additifs_frequents.csv
# =============================================================================


# --- 0. Packages et données ----------------------------------------------------
library(data.table)
library(arules)

dossier <- "data"   # données locales, non versionnées (voir data/README.md)
produits <- fread(file.path(dossier, "produits_clean.csv"),
                  colClasses = list(character = "code"))   # le code-barres reste du texte


# --- 1. Produits utilisables : additifs ET NOVA connus -------------------------
# additives_n = NA -> additifs inconnus (ex. la madeleine) : on ne peut pas dire « sans additif ».
# nova_group = NA  -> ces produits compteraient à tort comme « pas NOVA 4 » et fausseraient le lift.
# Résultat : 35 062 produits.
base <- produits[!is.na(additives_n) & !is.na(nova_group)]
nrow(base)


# --- 2. Construction des paniers (transactions) ----------------------------------
# Une transaction = un produit. Ses items = ses additifs + son groupe NOVA + son rayon.

# 2.1 Additifs : découper la liste aux virgules
adds <- strsplit(base$additives_tags, ",")

# 2.2 Garder le code principal (e322i -> e322), retirer "en:", majuscules, sans doublons.
#     Sans ça, le même additif compterait deux fois (E322 et E322I) et Apriori trouverait
#     des règles inutiles comme « E322I -> E322 ».
adds <- lapply(adds, function(x) unique(toupper(sub("en:", "", sub("(i|ii|iii|iv|v)$", "", x)))))

# 2.3 Garder seulement les vrais codes E (E + chiffre).
#     Base collaborative : 9 items non conformes retirés (noms en toutes lettres, autres langues,
#     ex. « AMINO-ACIDS », « CA:CARBONAT-ACID-DE-SODI... »). 275 -> 266 items.
adds <- lapply(adds, function(x) x[grepl("^E[0-9]", x)])

# 2.4 Panier final = additifs + "nova=..." + "rayon=..."
paniers <- Map(function(a, n, r) c(a, paste0("nova=", n), paste0("rayon=", r)),
               adds, base$nova_group, base$categorie)
paniers[1:3]
# ex. [[1]] "E450" "E500" "nova=4" "rayon=snacks_sales"

# 2.5 Format « transactions » d'arules (comme au TP 5)
trans <- as(paniers, "transactions")
summary(trans)
# 35 062 transactions, 266 items, densité 0,015 (≈ 4 items par panier).
# Items les plus fréquents : nova=4 (25 049 produits = 71 %), rayon=biscuits (13 182),
#   rayon=snacks_sales (10 379), E500 (9 808), nova=3 (8 565).
# -> 71 % des produits sont NOVA 4 : une règle « -> nova=4 » doit dépasser 71 % de confiance
#    pour avoir un lift > 1, et le lift maximal possible est 1 / 0,714 = 1,40.
# Taille des paniers : médiane 3, moyenne 3,9, max 32.
#   12 108 paniers de taille 2 (nova + rayon seulement) = 35 % des produits sans aucun additif.


# --- 3. Règles qui mènent à l'ultra-transformation (nova=4) ----------------------
# Rappel des mesures, pour une règle A -> B :
#   support    = part des produits qui ont A et B         (la règle est-elle fréquente ?)
#   confiance  = parmi les produits qui ont A, part avec B (la règle est-elle fiable ?)
#   lift       = confiance / fréquence de B                (mieux que le hasard si > 1)
# Paramètres : support >= 1 % (≈ 350 produits), confiance >= 50 %, partie droite = nova=4.
regles <- apriori(trans,
                  parameter  = list(supp = 0.01, conf = 0.5, minlen = 2),
                  appearance = list(rhs = "nova=4", default = "lhs"))

regles <- subset(regles, lift > 1)          # associations meilleures que le hasard
regles <- regles[!is.redundant(regles)]     # retirer les règles redondantes
length(regles)                              # -> 10 règles

inspect(head(sort(regles, by = "lift"), 10))
# Les 10 règles ont toutes confiance = 100 % et lift = 1,40 (le maximum possible) :
#   colorants      : E150a (caramel), E100 (curcumine), E160a (carotènes), E160b (rocou), E160
#   émulsifiants / épaississants : E476 (PGPR), E414 (gomme arabique), E407 (carraghénanes)
#   exhausteur de goût : E627 ; édulcorant : E420 (sorbitol)
# Exemple : « Quand un produit contient E150a, il est ultra-transformé dans 100 % des cas
#   (353 produits), soit 1,4 fois plus souvent que la moyenne. »
# Ce sont des additifs « cosmétiques » (aspect, texture, goût) : signaux parfaits du NOVA 4.
# Limite : NOVA est en partie défini par la présence de ces additifs cosmétiques ;
#   ces règles retrouvent donc en partie la définition de NOVA.


# --- 4. Les additifs les plus fréquents sont-ils de bons signaux ? ---------------
# conf = 0 : on garde toutes les règles, même faibles ; maxlen = 2 : un seul additif à gauche.
toutes <- apriori(trans,
                  parameter  = list(supp = 0.01, conf = 0, minlen = 2, maxlen = 2),
                  appearance = list(rhs = "nova=4", default = "lhs"))
frequents <- subset(toutes, lhs %in% c("E500", "E322", "E330", "E503", "E450", "E471"))
inspect(sort(frequents, by = "lift"))
#   additif   confiance   lift   produits
#   E471      100 %       1,40   1 885    \
#   E450      100 %       1,40   3 516     > signaux parfaits
#   E322      100 %       1,40   8 050    /
#   E330       94 %       1,32   4 924    \
#   E503       90 %       1,26   5 350     > signaux imparfaits (aussi dans des produits NOVA 3)
#   E500       89 %       1,24   8 719    /   <- le plus faible (bicarbonate, utilisé en cuisine)
# Aucun lift < 1 : la simple présence d'un additif est déjà liée au NOVA 4 (les produits sans
# additif sont surtout NOVA 1-3). On compare donc les additifs entre eux.


# --- 5. Sauvegarde des règles pour le rapport -----------------------------------
regles_dt <- as(regles, "data.frame")
fwrite(regles_dt, file.path(dossier, "regles_nova4.csv"))

frequents_dt <- as(sort(frequents, by = "lift"), "data.frame")
fwrite(frequents_dt, file.path(dossier, "regles_additifs_frequents.csv"))


# --- 6. Lien Q1-Q2 : ultra-transformation par famille nutritionnelle ------------
familles <- fread(file.path(dossier, "produits_clusters.csv"),
                  colClasses = list(character = "code"))

base_fam <- merge(base, familles, by = "code")    # INNER JOIN sur le code-barres
nrow(base_fam)

base_fam[, .(nb_produits      = .N,
             pct_nova4        = round(100 * mean(nova_group == 4), 1),
             additifs_moyenne = round(mean(additives_n), 1)),
         by = famille][order(famille)]
#   famille                          produits   % NOVA 4   additifs moyens
#   1 salés modérés (céréales/snacks)   14 335     64,2 %     1,7   -> intermédiaire
#   2 légers (yaourts)                   7 481     73,5 %     1,5   -> plus que la moyenne (71 %) !
#   3 gras, salés, protéinés (noix)      1 299     42,7 %     1,2   -> la moins transformée
#   4 sucrés + graisses saturées        10 942     83,1 %     2,8   -> la plus transformée
# Surprises :
# - La famille « légers », la meilleure composition, est plus ultra-transformée que la moyenne :
#   les produits allégés remplacent gras et sucre par des épaississants et des édulcorants.
# - La famille la plus grasse (fruits à coque) est la moins transformée (produits simples,
#   grillés et salés : NOVA 3).


# --- 7. Conclusion pour la question 2 et lien avec la question 1 -----------------
# Q2 : oui, on peut souvent reconnaître un produit ultra-transformé en lisant ses additifs.
#   Colorants (E150a, E160a...), épaississants (E407, E414) et certains émulsifiants
#   (E322, E471, E476) signalent un produit NOVA 4 dans 100 % des cas. Les additifs les plus
#   fréquents, comme les poudres à lever (E500, E503) et l'acide citrique (E330), sont des
#   signaux imparfaits : ils apparaissent aussi dans des produits simplement transformés.
# Lien Q1-Q2 : une bonne composition nutritionnelle ne garantit pas un produit peu transformé,
#   et inversement. Le Nutri-Score (ce qu'il y a dedans) et NOVA (comment c'est fabriqué)
#   mesurent deux choses différentes.
# Limites : NOVA est en partie défini par les additifs ; 35 % des produits n'ont aucun additif
#   (paniers de taille 2) ; additifs inconnus exclus (base collaborative).
