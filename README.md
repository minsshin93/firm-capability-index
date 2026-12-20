## Firm Capability Index from Firm–Product Networks

This repository contains R code for measuring firms’ export capability based on the products they export. It links each firm to six-digit product categories (HS6) that account for a larger share of the firm’s exports than of total exports. The method of reflections then summarizes these links to assess whether a firm exports relatively uncommon products that are also exported by firms with broader product portfolios. A leave-one-out correction prevents a firm’s own exports from directly raising the product scores used to calculate its capability. The code uses the score from the year before a market opens as a measure of the firm’s pre-entry capability. This score reflects firms’ export patterns, not a direct measure of physical productivity. The underlying firm-level data are not included.

## Method

1. Aggregate export values by firm, HS6 product, and year.
2. Calculate revealed comparative advantage (RCA) for each firm–product pair. The code creates a network link when `RCA > 1`.
3. Build an annual binary matrix linking firms to products in which they have revealed comparative advantage.
4. Apply four rounds of the method of reflections. In the leave-one-out correction, each product score excludes the focal firm; products exported by only one firm are excluded from that firm's leave-one-out average.
5. Return the fourth-round firm score as `k4_loo` and attach the prior calendar-year score to the market-opening risk set as `k4_loo_pre`.

## Notation

Let `f` index firms, `p` index HS6 products, and `t` index years. `X_fpt` is firm `f`'s export value in product `p` and year `t`. `RCA_fpt` compares product `p`'s share of firm `f`'s exports with product `p`'s share of total exports. The code sets `M_fpt = 1` when `RCA_fpt > 1`; otherwise, it sets `M_fpt = 0`.

- `k_f,0`: The number of products linked to firm `f` in the annual network (firm diversity).
- `κ_p,0`: The number of firms linked to product `p` in the annual network (product ubiquity).
- `k4_loo`: The firm's fourth-round capability score after the leave-one-out correction.

The method of reflections alternates between firms and products, updating each score from the scores of its linked nodes in the network. The leave-one-out correction removes the focal firm's contribution when calculating the product scores used for its capability measure.


## Input data

The code does not include firm-level data. `compute_loo_capability()` expects a preprocessed data frame with these columns:

- `shpname`: Firm identifier.
- `hs6`: HS6 product code.
- `shpmtquarter`: Shipment quarter, with the year in the first four characters.
- `total_valueofgoodsitemcifusd`: Export value in U.S. dollars.

