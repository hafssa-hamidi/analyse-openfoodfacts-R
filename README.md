# Au-delà du rayon

**Profils nutritionnels et ultra-transformation de 54 249 produits alimentaires vendus en France**

Projet de *Fouille de données avancée* — Master 2 IDEAL, Université de Lorraine (2026).
Analyse en **R** à partir des données ouvertes d'[Open Food Facts](https://world.openfoodfacts.org).

---

## Questions

1. **Les rayons correspondent-ils à la composition des produits ?** Si l'on regroupe les produits uniquement selon leurs nutriments (sucre, gras, sel…), retrouve-t-on les rayons céréales, biscuits, yaourts et snacks salés ? → *clustering*
2. **Peut-on reconnaître un produit ultra-transformé (NOVA 4) en lisant ses additifs ?** → *règles d'association*

## Résultats principaux

| Question | Résultat |
| --- | --- |
| Rayons vs composition | Les **yaourts** forment une famille nutritionnelle nette (99,6 %) et la plupart des **biscuits** aussi (78 %). Les **céréales** n'ont pas de famille propre : elles rejoignent les snacks salés (K-means) ou les biscuits (EM), jamais les produits légers. |
| Additifs et NOVA 4 | Colorants (E150a, E160a…), épaississants (E407, E414) et certains émulsifiants (E322, E471, E476) signalent un produit ultra-transformé dans **100 %** des cas. Les poudres à lever (E500, E503) et l'acide citrique (E330) sont des signaux imparfaits. |
| Lien entre les deux | Les produits **légers** sont plus souvent ultra-transformés (74 %) que la moyenne (71 %), et les fruits à coque, très gras, le sont le moins (43 %) : composition et transformation sont deux dimensions différentes. |

<p align="center">
  <img src="figures/eda_4_nova.png" width="48%" alt="Groupes NOVA par catégorie">
  <img src="figures/clust_2_acp.png" width="48%" alt="Familles K-means projetées sur l'ACP">
</p>

## Démarche

| Étape | Méthode | Script |
| --- | --- | --- |
| Construction de la base | Requête SQL avec **DuckDB** sur l'export complet (plusieurs millions de produits, 211 colonnes) → 17 colonnes, produits vendus en France, 4 rayons : 74 751 produits | `R/01_preparation.R` |
| Audit et nettoyage | Doublons, manquants (y compris cachés : « unknown »), valeurs impossibles, catégorie exacte par produit (20 502 produits hors périmètre retirés) → **54 249 produits** | `R/01_preparation.R` |
| Exploration | 5 figures : catégories, sucres, Nutri-Score, NOVA, additifs | `R/02_exploration.R` |
| Clustering | Centrage-réduction, **K-means** (k choisi par le coude et la silhouette), validation par **EM** (mélange de gaussiennes, indice de Rand ajusté), visualisation par **ACP** | `R/03_clustering.R` |
| Règles d'association | **Apriori** (support, confiance, lift) sur 35 062 paniers d'additifs, puis croisement avec les familles du clustering | `R/04_apriori.R` |

Chaque script est commenté et contient ses résultats.

## Reproduire l'analyse

1. Télécharger l'export CSV d'Open Food Facts (`en.openfoodfacts.org.products.csv.gz`) depuis [world.openfoodfacts.org/data](https://world.openfoodfacts.org/data) et le placer dans `data/` (voir [`data/README.md`](data/README.md)).
2. Installer les packages R :
   ```r
   install.packages(c("data.table", "duckdb", "ggplot2", "cluster", "mclust", "arules"))
   ```
3. Ouvrir R à la racine du projet et lancer les scripts dans l'ordre, de `01` à `04`.

## Structure

```
.
├── R/
│   ├── 01_preparation.R   # extraction, audit, nettoyage
│   ├── 02_exploration.R   # figures d'exploration
│   ├── 03_clustering.R    # K-means, silhouette, EM, ACP
│   └── 04_apriori.R       # règles d'association
├── figures/               # figures produites par les scripts
└── data/                  # données (non versionnées)
```

## Limites

- Base **collaborative** : erreurs de saisie et produits incomplets ; certaines valeurs invraisemblables subsistent.
- **Fibres** non utilisées dans le clustering (42 % de valeurs manquantes).
- Familles qui se chevauchent (silhouette ≈ 0,36) : seules les conclusions confirmées par K-means et EM sont présentées comme solides.
- NOVA est en partie défini par la présence d'additifs : les règles vers NOVA 4 retrouvent en partie sa définition.

## Équipe

Projet réalisé en trinôme : Hafssa Hamidi ([LinkedIn](https://www.linkedin.com/in/hafssa-hamidi-0a7593204)), [Membre 2], [Membre 3].

## Données

Données : © les contributeurs d'Open Food Facts, sous licence [Open Database License (ODbL)](https://opendatacommons.org/licenses/odbl/1-0/).
