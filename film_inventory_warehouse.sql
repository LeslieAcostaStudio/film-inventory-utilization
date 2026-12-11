-- CIS 467: Film Inventory Utilization Data Warehouse
-- Business case: identify film inventory that may warrant management review.
-- Grain: one row per film per store with current inventory.
-- Source tables: film, inventory, store, rental, customer, payment,
--                film_category, category (8 tables).
-- Aggregates are calculated in grouped subqueries before joining to avoid
-- inflating rental and payment totals.

USE sakila;

DROP TABLE IF EXISTS film_inventory_utilization_dw;

CREATE TABLE film_inventory_utilization_dw AS
SELECT
    f.film_id,
    f.title,
    f.release_year,
    f.rating,
    f.rental_rate,
    f.replacement_cost,

    -- FILM aggregate: number of films and average rates/costs by rating.
    fs.films_in_rating,
    fs.avg_rental_rate_for_rating,
    fs.avg_replacement_cost_for_rating,

    s.store_id,

    -- STORE + INVENTORY aggregate: total copies held by each store.
    st.store_inventory_copies,

    -- CATEGORY aggregate: representative category and number of films in it.
    cat.category_name,
    COALESCE(fc_agg.category_count, 0) AS category_count,
    cat.films_in_category,

    -- INVENTORY aggregate: current copies by film and store.
    inv.inventory_copies,

    -- RENTAL + CUSTOMER aggregates: rental count, unique customers, last rental.
    COALESCE(r.total_rentals, 0) AS total_rentals,
    COALESCE(r.unique_customers, 0) AS unique_customers,
    r.last_rental_date,

    -- PAYMENT aggregates: number of payments and total recorded revenue.
    COALESCE(p.payment_count, 0) AS payment_count,
    COALESCE(p.total_revenue, 0.00) AS total_revenue,

    ROUND(COALESCE(r.total_rentals, 0) / inv.inventory_copies, 2)
        AS rentals_per_current_copy,
    ROUND(COALESCE(p.total_revenue, 0.00) / inv.inventory_copies, 2)
        AS revenue_per_current_copy

FROM film f

JOIN (
    SELECT film_id, store_id, COUNT(*) AS inventory_copies
    FROM inventory
    GROUP BY film_id, store_id
) inv
    ON f.film_id = inv.film_id

JOIN store s
    ON inv.store_id = s.store_id

LEFT JOIN (
    SELECT
        s2.store_id,
        COUNT(i.inventory_id) AS store_inventory_copies
    FROM store s2
    JOIN inventory i
        ON s2.store_id = i.store_id
    GROUP BY s2.store_id
) st
    ON s.store_id = st.store_id

LEFT JOIN (
    SELECT
        rating,
        COUNT(*) AS films_in_rating,
        AVG(rental_rate) AS avg_rental_rate_for_rating,
        AVG(replacement_cost) AS avg_replacement_cost_for_rating
    FROM film
    GROUP BY rating
) fs
    ON f.rating = fs.rating

LEFT JOIN (
    SELECT
        i.film_id,
        i.store_id,
        COUNT(DISTINCT r.rental_id) AS total_rentals,
        COUNT(DISTINCT c.customer_id) AS unique_customers,
        MAX(r.rental_date) AS last_rental_date
    FROM inventory i
    LEFT JOIN rental r
        ON i.inventory_id = r.inventory_id
    LEFT JOIN customer c
        ON r.customer_id = c.customer_id
    GROUP BY i.film_id, i.store_id
) r
    ON inv.film_id = r.film_id
   AND inv.store_id = r.store_id

LEFT JOIN (
    SELECT
        i.film_id,
        i.store_id,
        COUNT(p.payment_id) AS payment_count,
        SUM(p.amount) AS total_revenue
    FROM inventory i
    JOIN rental r
        ON i.inventory_id = r.inventory_id
    JOIN payment p
        ON r.rental_id = p.rental_id
    GROUP BY i.film_id, i.store_id
) p
    ON inv.film_id = p.film_id
   AND inv.store_id = p.store_id

LEFT JOIN (
    SELECT
        fc.film_id,
        MIN(c.category_id) AS representative_category_id,
        COUNT(DISTINCT c.category_id) AS category_count
    FROM film_category fc
    JOIN category c
        ON fc.category_id = c.category_id
    GROUP BY fc.film_id
) fc_agg
    ON f.film_id = fc_agg.film_id

LEFT JOIN (
    SELECT
        c.category_id,
        c.name AS category_name,
        COUNT(DISTINCT fc.film_id) AS films_in_category
    FROM category c
    JOIN film_category fc
        ON c.category_id = fc.category_id
    GROUP BY c.category_id, c.name
) cat
    ON fc_agg.representative_category_id = cat.category_id;




