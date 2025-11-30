drop table if exists customer;
create table customer (
    customer_id int, -- ID клиента
    first_name varchar(100), -- Имя клиента
    last_name varchar(100), -- Фамилия клиента
    gender varchar(10), -- Пол
    DOB date, -- Дата рождения
    job_title varchar(255), -- Профессия
    job_industry_category varchar(100), -- Сфера деятельности
    wealth_segment varchar(50), -- Сегмент благосостояния
    deceased_indicator char(1), -- Индикатор актуального клиента
    owns_car varchar(3), -- Индикатор наличия автомобиля
    address text,  -- Адрес проживания
    postcode varchar(10),  -- Почтовый индекс
    state varchar(50),  -- Штаты
    country varchar(50),  -- Страна проживания
    property_valuation int -- Оценка имущества
);

drop table if exists product;
create table product (
    product_id int,  -- ID товара
    brand varchar(50),  -- Бренд товара
    product_line varchar(50),   -- Линейка продуктов
    product_class varchar(50),  -- Класс продукта
    product_size varchar(50), -- Размер продукта
    list_price decimal(10,2), -- Розничная цена
    standard_cost decimal(10,2) -- Стандартная себестоимость
);

drop table if exists product_cor;
create table product_cor as
 select *
 from (
 select *
  ,row_number() over(partition by product_id order by list_price desc) as rn
 from product)
where rn = 1;

drop table if exists orders;
create table orders (
    order_id int, -- ID заказа
    customer_id int, -- ID клиента
    order_date date,  -- Дата заказа
    online_order varchar (20),  -- Флаг онлайн-заказа
    order_status varchar(20) -- Статус заказа
);

drop table if exists order_items;
create table order_items (
    order_item_id int, -- ID позиции в заказе
    order_id int, -- ID заказа
    product_id int,  -- ID товара
    quantity decimal(10, 1), -- Количество товара
    item_list_price_at_sale decimal(10, 2),  -- Цена товара при продаже
    item_standard_cost_at_sale decimal(10, 2) -- Себестоимость товара при продаже
);

-- Задание 1
select 
    job_industry_category,
    count(*) as customer_count
from customer
group by job_industry_category
order by customer_count desc;

-- Задание 2
select
    extract (year from orders.order_date) as year,
    extract(month from orders.order_date) as month,
    customer.job_industry_category,
    sum(order_items.item_list_price_at_sale * order_items.quantity) as total_revenue
from orders
join order_items on orders.order_id = order_items.order_id
join customer on orders.customer_id = customer.customer_id
where orders.order_status = 'Approved'
group by 
    extract(year from orders.order_date),
    extract(month from orders.order_date),
    customer.job_industry_category
order by 
    year, 
    month, 
    customer.job_industry_category;

-- Задание 3
select
    product_cor.brand,
    count(distinct case when orders.online_order = 'True' and orders.order_status = 'Approved' then orders.order_id end) as online_orders_count
from product_cor 
left join order_items on product_cor.product_id = order_items.product_id
left join orders on order_items.order_id = orders.order_id
left join customer on orders.customer_id = customer.customer_id
    and customer.job_industry_category = 'IT'
    and orders.order_status = 'Approved'
group by product_cor.brand
order by online_orders_count desc;

-- Задание 4 (1)
select 
    customer.customer_id,
    customer.first_name,
    customer.last_name,
    count(distinct orders.order_id) as orders_count,
    sum(order_items.item_list_price_at_sale * order_items.quantity) as total_revenue,
    max(order_items.item_list_price_at_sale * order_items.quantity) as max_order_amount,
    min(order_items.item_list_price_at_sale * order_items.quantity) as min_order_amount,
    avg(order_items.item_list_price_at_sale * order_items.quantity) as avg_order_amount
from customer
left join orders on customer.customer_id = orders.customer_id
left join order_items on orders.order_id = order_items.order_id
group by customer.customer_id, customer.first_name, customer.last_name
order by total_revenue desc nulls last, orders_count desc nulls last;

-- Задание 4 (2)
select * from (
    select 
        customer.customer_id,
        customer.first_name,
        customer.last_name,
        count(orders.order_id) over (partition by customer.customer_id) as total_orders,
        sum(order_items.item_list_price_at_sale * order_items.quantity) over (partition by customer.customer_id) as total_revenue,
        max(order_items.item_list_price_at_sale * order_items.quantity) over (partition by customer.customer_id) as max_order_amount,
        min(order_items.item_list_price_at_sale * order_items.quantity) over (partition by customer.customer_id) as min_order_amount,
        avg(order_items.item_list_price_at_sale * order_items.quantity) over (partition by customer.customer_id) as avg_order_amount,
        row_number() over (partition by customer.customer_id order by orders.order_id) as row_number
    from customer
    left join orders on customer.customer_id = orders.customer_id
    left join order_items on orders.order_id = order_items.order_id
) ranked
where row_number = 1
order by total_revenue desc nulls last, total_orders desc nulls last;

-- Задание 5
with customer_totals as (
    select 
        customer.customer_id,
        customer.first_name,
        customer.last_name,
        coalesce(sum(order_items.item_list_price_at_sale * order_items.quantity), 0) as total_amount
    from customer
    left join orders on customer.customer_id = orders.customer_id
    left join order_items on orders.order_id = order_items.order_id
    group by customer.customer_id, customer.first_name, customer.last_name
),
ranked_customers as (
    select 
        customer_id,
        first_name,
        last_name,
        total_amount,
        rank() over (order by total_amount desc) as max_rank,
        rank() over (order by total_amount asc) as min_rank
    from customer_totals
)
select 
    first_name,
    last_name,
    total_amount,
    'MAX' as type
from ranked_customers
where max_rank <= 3

union all

select 
    first_name,
    last_name,
    total_amount,
    'MIN' as type
from ranked_customers
where min_rank <= 3

order by type, total_amount desc;

-- Задание 6
with ranked_orders as (
    select 
        customer.customer_id,
        customer.first_name,
        customer.last_name,
        orders.order_id,
        orders.order_date,
        order_items.item_list_price_at_sale * order_items.quantity as transaction_amount,
        row_number() over (partition by customer.customer_id order by orders.order_date, orders.order_id) as transaction_rank
    from customer
    join orders on customer.customer_id = orders.customer_id
    join order_items on orders.order_id = order_items.order_id
)
select 
    customer_id,
    first_name,
    last_name,
    order_id,
    order_date,
    transaction_amount
from ranked_orders
where transaction_rank = 2;

-- Задание 7
select 
    customer.first_name,
    customer.last_name,
    customer.job_title,
    max(o2.order_date - o1.order_date) as max_interval_days
from customer
join orders o1 on customer.customer_id = o1.customer_id
join orders o2 on customer.customer_id = o2.customer_id
where o2.order_date > o1.order_date
group by customer.customer_id, customer.first_name, customer.last_name, customer.job_title
having count(distinct o1.order_id) >= 2
order by max_interval_days desc;

-- Задание 8
with customer_revenue as (
    select 
        customer.customer_id,
        customer.first_name,
        customer.last_name,
        customer.wealth_segment,
        coalesce(sum(order_items.item_list_price_at_sale * order_items.quantity), 0) as total_revenue
    from customer
    left join orders on customer.customer_id = orders.customer_id
    left join order_items on orders.order_id = order_items.order_id
    group by customer.customer_id, customer.first_name, customer.last_name, customer.wealth_segment
),
ranked_customers as (
    select 
        customer_id,
        first_name,
        last_name,
        wealth_segment,
        total_revenue,
        row_number() over (partition by wealth_segment order by total_revenue desc) as rank_in_segment
    from customer_revenue
)
select
    first_name,
    last_name,
    wealth_segment,
    total_revenue,
    rank_in_segment
from ranked_customers
where rank_in_segment <= 5
order by wealth_segment, rank_in_segment;