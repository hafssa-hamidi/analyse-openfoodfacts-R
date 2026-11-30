# Beyond the Aisle

**Nutritional profiles and ultra-processing of 54,249 food products sold in France**

*Advanced Data Mining* project — Master's degree (M2) IDEAL, Université de Lorraine (2026).
Analysis in **R** using open data from [Open Food Facts](https://world.openfoodfacts.org).

---

## Research questions

1. **Do supermarket aisles match what is inside the products?** If products are grouped only by their nutrients (sugar, fat, salt…), do the breakfast cereals, biscuits, yogurts and salty snacks aisles reappear? → *clustering*
2. **Can an ultra-processed product (NOVA 4) be recognised from its additives?** → *association rules*

## Key findings

| Question | Finding |
| --- | --- |
| Aisles vs composition | **Yogurts** form a clear nutritional family (99.6%), and so do most **biscuits** (78%). **Breakfast cereals** have no family of their own: they join salty snacks (K-means) or biscuits (EM), never the light products. |
| Additives and NOVA 4 | Colourings (E150a, E160a…), thickeners (E407, E414) and some emulsifiers (E322, E471, E476) flag an ultra-processed product in **100%** of cases. Raising agents (E500, E503) and citric acid (E330) are weaker signals. |
| Link between the two | **Light** products are ultra-processed more often (74%) than average (71%), while nuts, the fattiest family, are the least processed (43%): nutritional composition and processing are two different dimensions. |

<p align="center">
  <img src="figures/eda_4_nova.png" width="48%" alt="NOVA groups by category">
  <img src="figures/clust_2_acp.png" width="48%" alt="K-means families projected on the first two PCA axes">
</p>

*Figures are labelled in French (catégorie = category, sucres = sugars, famille = family).*

## Approach

| Step | Method | Script |
| --- | --- | --- |
| Building the dataset | SQL query with **DuckDB** on the full export (millions of products, 211 columns) → 17 columns, products sold in France, 4 aisles: 74,751 products | `R/01_preparation.R` |
| Data quality audit and cleaning | Duplicates, missing values (including hidden ones such as "unknown"), impossible values, one exact category per product (20,502 out-of-scope products removed) → **54,249 products** | `R/01_preparation.R` |
| Exploratory analysis | 5 figures: categories, sugars, Nutri-Score, NOVA, additives | `R/02_exploration.R` |
| Clustering | Standardisation, **K-means** (k chosen with the elbow method and the silhouette), validation with **EM** (Gaussian mixture, adjusted Rand index), visualisation with **PCA** | `R/03_clustering.R` |
| Association rules | **Apriori** (support, confidence, lift) on 35,062 baskets of additives, then crossed with the clustering families | `R/04_apriori.R` |

Each script is commented (in French) and includes its results.

## How to reproduce

1. Download the Open Food Facts CSV export (`en.openfoodfacts.org.products.csv.gz`) from [world.openfoodfacts.org/data](https://world.openfoodfacts.org/data) and put it in `data/` (see [`data/README.md`](data/README.md)).
2. Install the R packages:
   ```r
   install.packages(c("data.table", "duckdb", "ggplot2", "cluster", "mclust", "arules"))
   ```
3. Open R at the project root and run the scripts in order, from `01` to `04`.

## Project structure

```
.
├── R/
│   ├── 01_preparation.R   # extraction, audit, cleaning
│   ├── 02_exploration.R   # exploratory figures
│   ├── 03_clustering.R    # K-means, silhouette, EM, PCA
│   └── 04_apriori.R       # association rules
├── figures/               # figures produced by the scripts
└── data/                  # data (not versioned)
```

## Limitations

- **Crowdsourced** database: data entry errors and incomplete products; some implausible values remain.
- **Fibre** not used in the clustering (42% missing values).
- Overlapping families (silhouette ≈ 0.36): only conclusions confirmed by both K-means and EM are presented as robust.
- NOVA is partly defined by the presence of additives, so the rules towards NOVA 4 partly reflect its definition.

## Data

Data © Open Food Facts contributors, under the [Open Database License (ODbL)](https://opendatacommons.org/licenses/odbl/1-0/).
