# =============================================================================
# Projet Fouille de données avancée (M2) — Open Food Facts
# Script 03 : clustering des produits selon leurs nutriments
# Question 1 : « Les rayons du supermarché disent-ils la vérité ? »
#   -> Si on range les produits uniquement selon leur composition
#      (sucre, gras, sel...), retrouve-t-on les 4 rayons ?
# Entrée : produits_clean.csv (script 01)
# Sorties : produits_clusters.csv (code + famille, pour P3),
#           clust_1_coude.png, clust_2_acp.png
# =============================================================================


# --- 0. Packages et données ----------------------------------------------------
library(data.table)
library(ggplot2)
library(cluster)   # silhouette
library(mclust)    # EM (mélange de gaussiennes) + indice de Rand ajusté

dossier <- "data"   # données locales, non versionnées (voir data/README.md)
produits <- fread(file.path(dossier, "produits_clean.csv"))

# Les 6 nutriments utilisés (pour 100 g).
# Fibres retirées : 42 % de valeurs manquantes (on aurait perdu une famille entière, ex. yaourts).
nutri <- c("energy-kcal_100g", "fat_100g", "saturated-fat_100g",
           "sugars_100g", "salt_100g", "proteins_100g")

# Le clustering a besoin de valeurs complètes : on garde les produits sans NA sur ces 6 nutriments.
# Résultat : 50 032 produits sur 54 249 (92 %).
complets <- produits[complete.cases(produits[, ..nutri])]
nrow(complets)


# --- 1. Centrer-réduire --------------------------------------------------------
# K-means repose sur des distances. Sans mise à l'échelle, l'énergie (centaines de kcal)
# écraserait le sel (quelques grammes). On transforme chaque variable :
#   valeur centrée-réduite = (valeur - moyenne) / écart-type
# Après ça, chaque variable a une moyenne de 0 et un écart-type de 1 : elles sont comparables.
round(sapply(complets[, ..nutri], sd), 2)   # écarts-types avant transformation
X <- scale(complets[, ..nutri])

# Vérification : moyennes = 0 et écarts-types = 1
round(colMeans(X), 2)
round(apply(X, 2, sd), 2)


# --- 2. K-means avec k = 4 -----------------------------------------------------
# On commence par 4 familles, comme les 4 rayons (le choix de k est vérifié aux étapes 4 et 5).
# nstart = 25 : 25 départs au hasard, on garde le meilleur. set.seed : résultats reproductibles.
set.seed(42)
km4 <- kmeans(X, centers = 4, nstart = 25)

km4$size                 # nombre de produits dans chaque famille
round(km4$centers, 2)    # le « produit moyen » de chaque famille (valeurs centrées-réduites)
# Lecture des centres (positif = plus que la moyenne, négatif = moins) :
#   Famille 1 « salés modérés »   : tout proche de 0 (énergie +0,31, sel +0,21, sucres -0,48)
#                                   -> famille intermédiaire, sans caractéristique forte
#   Famille 2 « légers »          : énergie -1,71, gras -1,13, protéines -0,70
#   Famille 3 « gras, salés, très protéinés » : protéines +3,37, gras +1,75, sel +0,81
#                                   -> fruits à coque, snacks au fromage
#   Famille 4 « sucrés + graisses saturées »  : sucres +1,07, saturées +1,04
#                                   -> biscuits au chocolat ou au beurre


# --- 3. Les familles correspondent-elles aux rayons ? ---------------------------
complets[, famille := km4$cluster]

# % par ligne : pour chaque rayon, répartition de ses produits dans les familles
# (en pourcentages car les rayons n'ont pas la même taille)
round(100 * prop.table(table(complets$categorie, complets$famille), margin = 1), 1)
#                   1     2     3     4
#   biscuits      19.4   1.6   0.9  78.1   -> majoritairement « sucrés + saturés »
#   cereales      88.3   2.8   2.6   6.3   -> surprise : avec les snacks salés (famille 1)
#   snacks_sales  72.3  10.5  10.8   6.4   -> éclatés en 3 profils
#   yaourts        0.3  99.6   0.1   0.0   -> rayon homogène (« légers »)


# --- 4. Choix de k : méthode du coude -------------------------------------------
# Inertie intra-classe = distance totale entre les produits et le centre de leur famille.
# Elle baisse toujours quand k augmente : on cherche le « coude » où la baisse ralentit.
set.seed(42)
inertie <- sapply(2:8, function(k) kmeans(X, centers = k, nstart = 10)$tot.withinss)

coude <- data.table(k = 2:8, inertie = inertie)
fig_coude <- ggplot(coude, aes(x = k, y = inertie)) +
  geom_line() + geom_point() +
  labs(title = "Méthode du coude", x = "Nombre de familles (k)", y = "Inertie intra-classe")
fig_coude
ggsave(file.path("figures", "clust_1_coude.png"), fig_coude, width = 6, height = 4)
# Résultat : forte baisse de 2 à 3 (≈ -45 000), puis descente régulière -> coude à k = 3,
# mais pas de coude net ensuite : un second critère est nécessaire.


# --- 5. Choix de k : silhouette -------------------------------------------------
# Silhouette d'un produit = (b - a) / max(a, b)
#   a = distance moyenne aux produits de sa famille
#   b = distance moyenne aux produits de la famille voisine la plus proche
# Proche de 1 = bien classé ; proche de 0 = entre deux familles ; négatif = mal classé.
# Calcul sur un échantillon de 5 000 produits : sur 50 000, il faudrait 2,5 milliards de distances.
set.seed(42)
idx <- sample(nrow(X), 5000)    # 5 000 numéros de lignes tirés au hasard
d   <- dist(X[idx, ])            # distances entre ces 5 000 produits

sil <- sapply(2:8, function(k) {
  km <- kmeans(X, centers = k, nstart = 10)
  mean(silhouette(km$cluster[idx], d)[, 3])
})

silh <- data.table(k = 2:8, silhouette = round(sil, 3))
silh
#   k = 2 : 0.320 | 3 : 0.349 | 4 : 0.362 | 5 : 0.369 | 6 : 0.371 | 7 : 0.369 | 8 : 0.383

# Décision : k = 4.
# Le coude est marqué à k = 3 et la silhouette atteint un plateau à partir de k = 4
# (0,36 contre 0,38 au maximum pour k = 8 : gain négligeable, principe de parcimonie).
# k = 4 est le meilleur compromis entre qualité et interprétabilité, et permet la comparaison
# avec les 4 rayons. La silhouette modérée (structure faible, 0,25-0,50) indique des familles
# qui se chevauchent : la composition des produits forme un continuum plutôt que des groupes
# nettement séparés.


# --- 6. Validation avec EM (mélange de gaussiennes, cours 03) --------------------
# Pourquoi EM : les familles se chevauchent (silhouette ≈ 0,35). EM donne à chaque produit une
# probabilité d'appartenance et accepte des familles de formes et tailles différentes.
# Pourquoi pas DBSCAN : sur un continuum, il tend à former une seule grande classe, et il ne
# permet pas de fixer k = 4, nécessaire pour comparer avec les rayons.
# Calcul sur le même échantillon de 5 000 produits (temps de calcul).
set.seed(42)
em4 <- Mclust(X[idx, ], G = 4)
summary(em4)
# Modèle retenu : VVV (familles ellipsoïdales de volume, forme et orientation variables).

# Comparaison K-means / EM sur les mêmes produits (les numéros de familles peuvent différer)
table(kmeans = km4$cluster[idx], em = em4$classification)
adjustedRandIndex(km4$cluster[idx], em4$classification)
# ARI = 0,37 : accord modéré (1 = mêmes familles, 0 = accord dû au hasard).
#   Accord fort : famille 2 « légers » (-> EM 4) et famille 4 « sucrés + saturés » (-> EM 1).
#   Désaccord   : famille 1 « salés modérés », éclatée entre EM 1, 2 et 3.

# Les rayons vus par EM
round(100 * prop.table(table(complets$categorie[idx], em4$classification), margin = 1), 1)
# Yaourts : toujours regroupés dans une seule famille (EM 4).
# Céréales : avec les biscuits (EM 1), alors que K-means les met avec les snacks salés.


# --- 7. Sauvegarde des familles pour P3 (Apriori par famille) -------------------
fwrite(complets[, .(code, famille)], file.path(dossier, "produits_clusters.csv"))


# --- 8. Visualisation : ACP (cours 04) --------------------------------------------
# 6 nutriments = 6 dimensions, impossible à dessiner. L'ACP cherche les 2 directions qui
# montrent le plus de différences entre produits, pour faire une carte en 2D.
acp <- prcomp(X[idx, ])          # données déjà centrées-réduites

# Part d'information gardée par les 2 premiers axes : 45,2 % + 24,3 % = 69,5 %
summary(acp)$importance[2, 1:2]

# Poids des nutriments dans chaque axe (pour nommer les axes)
round(acp$rotation[, 1:2], 2)
# Axe 1 : énergie -0,57, gras -0,57, saturées -0,48 -> « riche (gauche) <-> léger (droite) »
# Axe 2 : sucres -0,66 (bas) / protéines +0,58, sel +0,30 (haut) -> « sucré <-> salé et protéiné »

carte <- data.table(axe1 = acp$x[, 1], axe2 = acp$x[, 2],
                    famille = factor(km4$cluster[idx]))
fig_acp <- ggplot(carte, aes(x = axe1, y = axe2, color = famille)) +
  geom_point(alpha = 0.4, size = 0.8) +
  labs(title = "Les 4 familles K-means projetées sur les 2 premiers axes de l'ACP",
       x = "Axe 1 : riche <-> léger (45 %)",
       y = "Axe 2 : sucré <-> salé et protéiné (24 %)",
       color = "Famille")
fig_acp
ggsave(file.path("figures", "clust_2_acp.png"), fig_acp, width = 7, height = 5)
# Lecture : famille 2 (légers) à droite, famille 4 (sucrés) en bas à gauche,
# famille 3 (protéinés) en haut à gauche, famille 1 au milieu (intermédiaire).


# --- 9. Conclusion pour la question 1 ---------------------------------------------
# - Yaourts : le rayon dit la vérité (une seule famille « légers », avec K-means et EM).
# - Biscuits : en grande partie (majorité « sucrés + graisses saturées » avec les 2 méthodes).
# - Snacks salés : plusieurs profils (chips, snacks allégés, fruits à coque protéinés).
# - Céréales : pas de famille propre. Selon la méthode, elles rejoignent les snacks salés
#   (K-means) ou les biscuits (EM), mais jamais les produits légers. Elles se situent entre
#   le sucré et le salé : la famille 1 est intermédiaire (centres proches de 0, éclatée par EM,
#   au milieu de la carte ACP).
# Limites : fibres non utilisées ; silhouette modérée ; silhouette, EM et ACP calculées sur
# un échantillon de 5 000 produits.
