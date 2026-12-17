-- Приложение Б. Серверные функции и триггеры
-- Выполнить после A.sql в той же базе PostgreSQL 17.

BEGIN;
SET LOCAL search_path = public;

-- Б.1 Функции PostgreSQL

CREATE FUNCTION public.apply_order_material_stock() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
DECLARE
    completed boolean;
    used integer := 0;
    old_order integer;
    new_order integer;
    old_material varchar(50);
    new_material varchar(50);
BEGIN
    IF TG_OP <> 'INSERT' THEN
        old_order := OLD.id_order;
        old_material := OLD.name_material;
    END IF;

    IF TG_OP <> 'DELETE' THEN
        new_order := NEW.id_order;
        new_material := NEW.name_material;
    END IF;

    PERFORM 1 FROM "Order"
    WHERE id_order IN (old_order, new_order)
    ORDER BY id_order FOR UPDATE;

    PERFORM 1 FROM Material
    WHERE name_material IN (old_material, new_material)
    ORDER BY name_material FOR UPDATE;

    IF TG_OP <> 'DELETE' THEN
        SELECT status_order INTO STRICT completed
        FROM "Order"
        WHERE id_order = NEW.id_order;

        IF NEW.quantity_material_contains IS NOT NULL
           AND NEW.quantity_material_contains <= 0 THEN
            RAISE EXCEPTION 'Количество материала должно быть больше нуля.';
        END IF;

        IF completed THEN
            IF NEW.quantity_material_contains IS NULL THEN
                RAISE EXCEPTION
                    'Укажите расход материала «%».', NEW.name_material;
            END IF;

            used := NEW.quantity_material_contains;
        END IF;
    END IF;

    -- Возвращаем ранее списанное количество перед пересчётом.
    IF TG_OP <> 'INSERT' AND OLD.stock_applied > 0 THEN
        UPDATE Material
        SET quantity_material = quantity_material + OLD.stock_applied
        WHERE name_material = OLD.name_material;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Материал «%» не найден.', OLD.name_material;
        END IF;
    END IF;

    -- Списываем новое количество, только если его хватает.
    IF used > 0 THEN
        UPDATE Material
        SET quantity_material = quantity_material - used
        WHERE name_material = NEW.name_material
          AND quantity_material >= used;

        IF NOT FOUND THEN
            RAISE EXCEPTION
                'Недостаточно материала «%» на складе.', NEW.name_material;
        END IF;
    END IF;

    IF TG_OP = 'DELETE' THEN
        RETURN OLD;
    END IF;

    NEW.stock_applied := used;
    RETURN NEW;
END;
$$;

CREATE FUNCTION public.apply_order_status_stock() RETURNS trigger
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
DECLARE
    material_name varchar(50);
BEGIN
    FOR material_name IN
        SELECT name_material
        FROM Contains
        WHERE id_order = NEW.id_order
        ORDER BY name_material
    LOOP
        UPDATE Contains
        SET quantity_material_contains = quantity_material_contains
        WHERE id_order = NEW.id_order
          AND name_material = material_name;
    END LOOP;

    RETURN NEW;
END;
$$;

CREATE FUNCTION public.archive_order_before_delete() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    insert into order_archive
    (
        id_order,
        company_number_admin,
        id_master,
        id_client,
        number_expense,
        status_order,
        date_and_time_order,
        deleted_at
    )
    values
    (
        old.id_order,
        old.company_number_admin,
        old.id_master,
        old.id_client,
        old.number_expense,
        old.status_order,
        old.date_and_time_order,
        current_timestamp
    );

    return old;
end;
$$;

CREATE FUNCTION public.check_order_date_before_save() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    if new.date_and_time_order < date '2020-01-01' then
        raise exception 'Дата заказа не может быть раньше 01.01.2020.';
    end if;

    return new;
end;
$$;

CREATE FUNCTION public.check_schedule_time_before_save() RETURNS trigger
    LANGUAGE plpgsql
    AS $$
begin
    if new.recording_time_before_schedule <= new.recording_time_from_schedule then
        raise exception 'Время окончания записи должно быть позже времени начала.';
    end if;

    return new;
end;
$$;

CREATE FUNCTION public.get_order_services_sum(p_order_id integer) RETURNS numeric
    LANGUAGE plpgsql
    AS $$
declare
    result numeric(10, 2);
begin
    select coalesce(sum(s.cost_service), 0)
    into result
    from Includes i
    join Service s on i.name_service = s.name_service
    where i.id_order = p_order_id;

    return result;
end;
$$;

CREATE FUNCTION public.get_orders_report(p_start_date date, p_end_date date) RETURNS TABLE(order_id integer, order_date date, client_name character varying, master_name character varying, status_text text, services text, services_sum numeric, cheque_sum integer)
    LANGUAGE plpgsql
    AS $$
begin
    return query
    select
        o.id_order as order_id,
        o.date_and_time_order as order_date,
        c.full_name_client as client_name,
        m.full_name_master as master_name,

        case
            when o.status_order = true then 'Выполнен'
            else 'Не выполнен'
        end as status_text,

        coalesce(
            string_agg(distinct s.name_service, ', '),
            'Услуги не указаны'
        ) as services,

        get_order_services_sum(o.id_order) as services_sum,

        coalesce(e.cheque_expense, 0) as cheque_sum

    from "Order" o
    join Client c on o.id_client = c.id_client
    join Master m on o.id_master = m.id_master
    left join Expense e on o.number_expense = e.number_expense
    left join Includes i on o.id_order = i.id_order
    left join Service s on i.name_service = s.name_service

    where o.date_and_time_order between p_start_date and p_end_date

    group by
        o.id_order,
        o.date_and_time_order,
        c.full_name_client,
        m.full_name_master,
        o.status_order,
        e.cheque_expense

    order by o.date_and_time_order desc, o.id_order desc;
end;
$$;

CREATE FUNCTION public.save_order_with_stock(p_id integer, p_admin text, p_master integer, p_client integer, p_done boolean, p_date date, p_from time without time zone, p_before time without time zone, p_services jsonb, p_materials jsonb) RETURNS integer
    LANGUAGE plpgsql
    SET search_path TO 'public'
    AS $$
DECLARE
    saved_id integer;
BEGIN
    IF p_id IS NULL THEN
        INSERT INTO "Order" (
            company_number_admin,
            id_master,
            id_client,
            status_order,
            date_and_time_order,
            recording_time_from_order,
            recording_time_before_order
        )
        VALUES (
            p_admin, p_master, p_client, false,
            p_date, p_from, p_before
        )
        RETURNING id_order INTO saved_id;
    ELSE
        UPDATE "Order"
        SET company_number_admin = p_admin,
            id_master = p_master,
            id_client = p_client,
            status_order = false,
            date_and_time_order = p_date,
            recording_time_from_order = p_from,
            recording_time_before_order = p_before
        WHERE id_order = p_id
        RETURNING id_order INTO saved_id;

        IF NOT FOUND THEN
            RAISE EXCEPTION 'Заказ не найден.';
        END IF;

        DELETE FROM Includes WHERE id_order = saved_id;
        DELETE FROM Contains WHERE id_order = saved_id;
    END IF;

    INSERT INTO Includes (name_service, id_order)
    SELECT item->>'Name', saved_id
    FROM jsonb_array_elements(p_services) item;

    INSERT INTO Contains (
        name_material, id_order, quantity_material_contains
    )
    SELECT
        item->>'Name',
        saved_id,
        (item->>'Quantity')::integer
    FROM jsonb_array_elements(p_materials) item;

    UPDATE "Order"
    SET status_order = p_done
    WHERE id_order = saved_id;

    RETURN saved_id;
END;
$$;

-- Б.2 Триггеры PostgreSQL

CREATE TRIGGER trg_archive_order_before_delete BEFORE DELETE ON public."Order" FOR EACH ROW EXECUTE FUNCTION public.archive_order_before_delete();

CREATE TRIGGER trg_check_order_date_before_save BEFORE INSERT OR UPDATE ON public."Order" FOR EACH ROW EXECUTE FUNCTION public.check_order_date_before_save();

CREATE TRIGGER trg_check_schedule_time_before_save BEFORE INSERT OR UPDATE ON public.schedule FOR EACH ROW EXECUTE FUNCTION public.check_schedule_time_before_save();

CREATE TRIGGER trg_order_material_stock BEFORE INSERT OR DELETE OR UPDATE ON public.contains FOR EACH ROW EXECUTE FUNCTION public.apply_order_material_stock();

CREATE TRIGGER trg_order_status_stock AFTER UPDATE OF status_order ON public."Order" FOR EACH ROW EXECUTE FUNCTION public.apply_order_status_stock();

-- Б.3 Процедура сохранения заказа

CREATE PROCEDURE public.save_order(
    INOUT p_id integer, IN p_admin text, IN p_master integer,
    IN p_client integer, IN p_done boolean, IN p_date date,
    IN p_from time, IN p_before time,
    IN p_services jsonb, IN p_materials jsonb
)
LANGUAGE plpgsql
AS $$
BEGIN
    p_id := public.save_order_with_stock(
        p_id, p_admin, p_master, p_client, p_done, p_date,
        p_from, p_before, p_services, p_materials
    );
END;
$$;

COMMIT;
