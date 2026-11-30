# =============================================================================
# Projet Fouille de données avancée (M2) — Open Food Facts
# Script 02 : exploration de la table propre (5 figures)
# Entrée  : data/produits_clean.csv (script 01)
# Sorties : figures/eda_1_categories.png ... figures/eda_5_top_additifs.png
# =============================================================================

library(data.table)
library(ggplot2)

dossier  <- "data"   # données locales, non versionnées (voir data/README.md)
produits <- fread(file.path(dossier, "produits_clean.csv"),
                  colClasses = list(character = "code"))


# --- Figure 1 : nombre de produits par catégorie -------------------------------
# Base déséquilibrée : biscuits 38 %, snacks salés 30 %, yaourts 18 %, céréales 14 %
# -> les comparaisons entre rayons se font en pourcentages.
fig1 <- ggplot(produits, aes(x = categorie)) +
  geom_bar(fill = "steelblue") +
  labs(title = "Nombre de produits par catégorie",
       x = "Catégorie", y = "Nombre de produits")
fig1
ggsave(file.path("figures", "eda_1_categories.png"), fig1, width = 7, height = 4)


# --- Figure 2 : sucres par catégorie ---------------------------------------------
# Médianes : biscuits ≈ 29 g, céréales ≈ 17 g, yaourts ≈ 11 g, snacks ≈ 2 g pour 100 g.
# Le rayon céréales est le plus dispersé : il n'est pas homogène.
fig2 <- ggplot(produits, aes(x = categorie, y = sugars_100g)) +
  geom_boxplot(fill = "steelblue") +
  labs(title = "Teneur en sucres par catégorie",
       x = "Catégorie", y = "Sucres (g pour 100 g)")
fig2
ggsave(file.path("figures", "eda_2_sucres.png"), fig2, width = 7, height = 4)


# --- Figure 3 : Nutri-Score par catégorie (en part des produits) ------------------
# Biscuits surtout E, snacks surtout D, yaourts surtout C, céréales les plus variées.
fig3 <- ggplot(produits[!is.na(nutriscore_grade)],
               aes(x = categorie, fill = nutriscore_grade)) +
  geom_bar(position = "fill") +
  scale_fill_manual(values = c(a = "#038141", b = "#85BB2F", c = "#FECB02",
                               d = "#EE8100", e = "#E63E11")) +
  labs(title = "Répartition du Nutri-Score par catégorie",
       x = "Catégorie", y = "Part des produits", fill = "Nutri-Score")
fig3
ggsave(file.path("figures", "eda_3_nutriscore.png"), fig3, width = 7, height = 4)


# --- Figure 4 : groupes NOVA par catégorie -----------------------------------------
# NOVA 4 majoritaire dans les 4 rayons (jusqu'à 85 % des biscuits).
# Comparée à la figure 3 : un bon Nutri-Score ne garantit pas un produit peu transformé.
fig4 <- ggplot(produits[!is.na(nova_group)],
               aes(x = categorie, fill = factor(nova_group))) +
  geom_bar(position = "fill") +
  scale_fill_manual(values = c("1" = "#038141", "2" = "#85BB2F",
                               "3" = "#EE8100", "4" = "#E63E11")) +
  labs(title = "Répartition des groupes NOVA par catégorie",
       x = "Catégorie", y = "Part des produits", fill = "Groupe NOVA")
fig4
ggsave(file.path("figures", "eda_4_nova.png"), fig4, width = 7, height = 4)


# --- Figure 5 : les 15 additifs les plus fréquents ----------------------------------
# On découpe la liste, on garde le code principal (e322i -> e322) et on retire les doublons.
listes <- strsplit(produits$additives_tags, ",")
listes <- lapply(listes, function(x) unique(sub("(i|ii|iii|iv|v)$", "", x)))
tous_additifs <- unlist(listes)
top15 <- head(sort(table(tous_additifs), decreasing = TRUE), 15)

top15_dt <- as.data.table(top15)
setnames(top15_dt, c("additif", "nb_produits"))
top15_dt[, additif := toupper(sub("en:", "", additif))]

fig5 <- ggplot(top15_dt, aes(x = reorder(additif, nb_produits), y = nb_produits)) +
  geom_col(fill = "steelblue") +
  coord_flip() +
  labs(title = "Les 15 additifs les plus fréquents",
       x = "Additif", y = "Nombre de produits")
fig5
ggsave(file.path("figures", "eda_5_top_additifs.png"), fig5, width = 7, height = 5)
# E500 (bicarbonate) en tête : fréquent ne veut pas dire révélateur d'ultra-transformation.
