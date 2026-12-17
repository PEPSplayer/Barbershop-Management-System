-- Приложение А. Структура базы данных
-- Выполнить первым в пустой базе PostgreSQL 17.

BEGIN;
SET LOCAL search_path = public;

-- А.1 Таблицы и последовательности

CREATE TABLE public."Order" (
    id_order integer NOT NULL,
    company_number_admin character(11) NOT NULL,
    id_master integer NOT NULL,
    id_client integer NOT NULL,
    number_expense integer,
    status_order boolean NOT NULL,
    date_and_time_order date NOT NULL,
    recording_time_from_order time without time zone,
    recording_time_before_order time without time zone
);

CREATE SEQUENCE public."Order_id_order_seq"
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public."Order_id_order_seq" OWNED BY public."Order".id_order;

CREATE TABLE public.administrator (
    admin_full_name_admin character varying(50) NOT NULL,
    company_number_admin character(11) NOT NULL,
    login_admin character varying(50) NOT NULL,
    password_hash_admin character varying(64) NOT NULL,
    role_admin character varying(30) DEFAULT 'admin'::character varying NOT NULL
);

CREATE TABLE public.client (
    id_client integer NOT NULL,
    full_name_client character varying(50) NOT NULL,
    phone_number_client character(11) NOT NULL
);

CREATE SEQUENCE public.client_id_client_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.client_id_client_seq OWNED BY public.client.id_client;

CREATE TABLE public.contains (
    name_material character varying(50) NOT NULL,
    id_order integer NOT NULL,
    quantity_material_contains integer DEFAULT 1,
    stock_applied integer DEFAULT 0 NOT NULL
);

CREATE TABLE public.expense (
    number_expense integer NOT NULL,
    cheque_expense integer NOT NULL,
    payment_date_expense date NOT NULL
);

CREATE SEQUENCE public.expense_number_expense_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.expense_number_expense_seq OWNED BY public.expense.number_expense;

CREATE TABLE public.includes (
    name_service character varying(50) NOT NULL,
    id_order integer NOT NULL
);

CREATE TABLE public.master (
    id_master integer NOT NULL,
    full_name_master character varying(50) NOT NULL
);

CREATE SEQUENCE public.master_id_master_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.master_id_master_seq OWNED BY public.master.id_master;

CREATE TABLE public.material (
    name_material character varying(50) NOT NULL,
    kategory_material character varying(50) NOT NULL,
    quantity_material integer DEFAULT 0 NOT NULL
);

CREATE TABLE public.order_archive (
    archive_id integer NOT NULL,
    id_order integer NOT NULL,
    company_number_admin character(11) NOT NULL,
    id_master integer NOT NULL,
    id_client integer NOT NULL,
    number_expense integer,
    status_order boolean NOT NULL,
    date_and_time_order date NOT NULL,
    deleted_at timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE SEQUENCE public.order_archive_archive_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.order_archive_archive_id_seq OWNED BY public.order_archive.archive_id;

CREATE TABLE public.schedule (
    recording_time_from_schedule time without time zone NOT NULL,
    recording_time_before_schedule time without time zone NOT NULL,
    date_schedule date NOT NULL,
    id_schedule integer NOT NULL,
    company_number_admin character(11) NOT NULL,
    id_master integer NOT NULL
);

CREATE SEQUENCE public.schedule_id_schedule_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.schedule_id_schedule_seq OWNED BY public.schedule.id_schedule;

CREATE TABLE public.service (
    name_service character varying(50) NOT NULL,
    cost_service numeric(10,0) NOT NULL,
    kategory_service character varying(50) NOT NULL
);

CREATE TABLE public.shipment (
    number_shipment integer NOT NULL,
    id_supplier integer NOT NULL,
    date_shipment date NOT NULL,
    materials_number_shipment integer NOT NULL,
    name_material character varying(50)
);

CREATE SEQUENCE public.shipment_number_shipment_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.shipment_number_shipment_seq OWNED BY public.shipment.number_shipment;

CREATE TABLE public.supplier (
    id_supplier integer NOT NULL,
    contact_supplier character(11) NOT NULL
);

CREATE SEQUENCE public.supplier_id_supplier_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.supplier_id_supplier_seq OWNED BY public.supplier.id_supplier;

CREATE TABLE public.user_action_log (
    log_id integer NOT NULL,
    company_number_admin character(11),
    admin_full_name character varying(50),
    role_admin character varying(30),
    action_type character varying(50) NOT NULL,
    action_description text NOT NULL,
    action_date timestamp without time zone DEFAULT CURRENT_TIMESTAMP NOT NULL
);

CREATE SEQUENCE public.user_action_log_log_id_seq
    AS integer
    START WITH 1
    INCREMENT BY 1
    NO MINVALUE
    NO MAXVALUE
    CACHE 1;

ALTER SEQUENCE public.user_action_log_log_id_seq OWNED BY public.user_action_log.log_id;

-- А.2 Представления

CREATE VIEW public.v_orders_full AS
 SELECT o.id_order,
    o.company_number_admin,
    o.id_client,
    o.id_master,
    o.number_expense,
    a.admin_full_name_admin AS administrator_name,
    c.full_name_client AS client_name,
    c.phone_number_client AS client_phone,
    m.full_name_master AS master_name,
    COALESCE((((('№'::text || e.number_expense) || ' — '::text) || e.cheque_expense) || ' руб.'::text), 'Без чека'::text) AS expense_info,
    o.date_and_time_order,
    o.status_order,
        CASE
            WHEN (o.status_order = true) THEN 'Выполнен'::text
            ELSE 'Не выполнен'::text
        END AS status_text
   FROM ((((public."Order" o
     JOIN public.administrator a ON ((o.company_number_admin = a.company_number_admin)))
     JOIN public.client c ON ((o.id_client = c.id_client)))
     JOIN public.master m ON ((o.id_master = m.id_master)))
     LEFT JOIN public.expense e ON ((o.number_expense = e.number_expense)));

CREATE VIEW public.v_schedule_full AS
 SELECT s.id_schedule,
    s.company_number_admin,
    s.id_master,
    a.admin_full_name_admin AS administrator_name,
    m.full_name_master AS master_name,
    s.date_schedule,
    s.recording_time_from_schedule,
    s.recording_time_before_schedule
   FROM ((public.schedule s
     JOIN public.administrator a ON ((s.company_number_admin = a.company_number_admin)))
     JOIN public.master m ON ((s.id_master = m.id_master)));

-- А.3 Значения по умолчанию и первичные ключи

ALTER TABLE ONLY public."Order" ALTER COLUMN id_order SET DEFAULT nextval('public."Order_id_order_seq"'::regclass);

ALTER TABLE ONLY public.client ALTER COLUMN id_client SET DEFAULT nextval('public.client_id_client_seq'::regclass);

ALTER TABLE ONLY public.expense ALTER COLUMN number_expense SET DEFAULT nextval('public.expense_number_expense_seq'::regclass);

ALTER TABLE ONLY public.master ALTER COLUMN id_master SET DEFAULT nextval('public.master_id_master_seq'::regclass);

ALTER TABLE ONLY public.order_archive ALTER COLUMN archive_id SET DEFAULT nextval('public.order_archive_archive_id_seq'::regclass);

ALTER TABLE ONLY public.schedule ALTER COLUMN id_schedule SET DEFAULT nextval('public.schedule_id_schedule_seq'::regclass);

ALTER TABLE ONLY public.shipment ALTER COLUMN number_shipment SET DEFAULT nextval('public.shipment_number_shipment_seq'::regclass);

ALTER TABLE ONLY public.supplier ALTER COLUMN id_supplier SET DEFAULT nextval('public.supplier_id_supplier_seq'::regclass);

ALTER TABLE ONLY public.user_action_log ALTER COLUMN log_id SET DEFAULT nextval('public.user_action_log_log_id_seq'::regclass);

ALTER TABLE ONLY public.order_archive
    ADD CONSTRAINT order_archive_pkey PRIMARY KEY (archive_id);

ALTER TABLE ONLY public.administrator
    ADD CONSTRAINT pk_administrator PRIMARY KEY (company_number_admin);

ALTER TABLE ONLY public.client
    ADD CONSTRAINT pk_client PRIMARY KEY (id_client);

ALTER TABLE ONLY public.contains
    ADD CONSTRAINT pk_contains PRIMARY KEY (name_material, id_order);

ALTER TABLE ONLY public.expense
    ADD CONSTRAINT pk_expense PRIMARY KEY (number_expense);

ALTER TABLE ONLY public.includes
    ADD CONSTRAINT pk_includes PRIMARY KEY (name_service, id_order);

ALTER TABLE ONLY public.master
    ADD CONSTRAINT pk_master PRIMARY KEY (id_master);

ALTER TABLE ONLY public.material
    ADD CONSTRAINT pk_material PRIMARY KEY (name_material);

ALTER TABLE ONLY public."Order"
    ADD CONSTRAINT pk_order PRIMARY KEY (id_order);

ALTER TABLE ONLY public.schedule
    ADD CONSTRAINT pk_schedule PRIMARY KEY (id_schedule);

ALTER TABLE ONLY public.service
    ADD CONSTRAINT pk_service PRIMARY KEY (name_service);

ALTER TABLE ONLY public.shipment
    ADD CONSTRAINT pk_shipment PRIMARY KEY (number_shipment);

ALTER TABLE ONLY public.supplier
    ADD CONSTRAINT pk_supplier PRIMARY KEY (id_supplier);

ALTER TABLE ONLY public.user_action_log
    ADD CONSTRAINT user_action_log_pkey PRIMARY KEY (log_id);

-- А.4 Индексы

CREATE UNIQUE INDEX administrator_login_uq ON public.administrator USING btree (login_admin);

CREATE UNIQUE INDEX administrator_pk ON public.administrator USING btree (company_number_admin);

CREATE UNIQUE INDEX client_pk ON public.client USING btree (id_client);

CREATE INDEX commits_fk ON public.shipment USING btree (id_supplier);

CREATE INDEX compose_fk ON public.schedule USING btree (company_number_admin);

CREATE INDEX contains2_fk ON public.contains USING btree (id_order);

CREATE INDEX contains_fk ON public.contains USING btree (name_material);

CREATE UNIQUE INDEX contains_pk ON public.contains USING btree (name_material, id_order);

CREATE UNIQUE INDEX expense_pk ON public.expense USING btree (number_expense);

CREATE INDEX forms_out_fk ON public."Order" USING btree (company_number_admin);

CREATE INDEX generates_fk ON public."Order" USING btree (id_client);

CREATE INDEX have_fk ON public.schedule USING btree (id_master);

CREATE INDEX includes2_fk ON public.includes USING btree (id_order);

CREATE INDEX includes_fk ON public.includes USING btree (name_service);

CREATE UNIQUE INDEX includes_pk ON public.includes USING btree (name_service, id_order);

CREATE UNIQUE INDEX master_pk ON public.master USING btree (id_master);

CREATE UNIQUE INDEX material_pk ON public.material USING btree (name_material);

CREATE UNIQUE INDEX order_pk ON public."Order" USING btree (id_order);

CREATE INDEX performs_fk ON public."Order" USING btree (id_master);

CREATE UNIQUE INDEX schedule_pk ON public.schedule USING btree (id_schedule);

CREATE INDEX sends_fk ON public."Order" USING btree (number_expense);

CREATE UNIQUE INDEX service_pk ON public.service USING btree (name_service);

CREATE UNIQUE INDEX shipment_pk ON public.shipment USING btree (number_shipment);

CREATE UNIQUE INDEX supplier_pk ON public.supplier USING btree (id_supplier);

-- А.5 Внешние ключи

ALTER TABLE ONLY public.contains
    ADD CONSTRAINT fk_contains_contains2_order FOREIGN KEY (id_order) REFERENCES public."Order"(id_order) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.contains
    ADD CONSTRAINT fk_contains_contains_material FOREIGN KEY (name_material) REFERENCES public.material(name_material) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.includes
    ADD CONSTRAINT fk_includes_includes2_order FOREIGN KEY (id_order) REFERENCES public."Order"(id_order) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.includes
    ADD CONSTRAINT fk_includes_includes_service FOREIGN KEY (name_service) REFERENCES public.service(name_service) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public."Order"
    ADD CONSTRAINT fk_order_forms_out_administ FOREIGN KEY (company_number_admin) REFERENCES public.administrator(company_number_admin) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public."Order"
    ADD CONSTRAINT fk_order_generates_client FOREIGN KEY (id_client) REFERENCES public.client(id_client) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public."Order"
    ADD CONSTRAINT fk_order_performs_master FOREIGN KEY (id_master) REFERENCES public.master(id_master) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public."Order"
    ADD CONSTRAINT fk_order_sends_expense FOREIGN KEY (number_expense) REFERENCES public.expense(number_expense) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.schedule
    ADD CONSTRAINT fk_schedule_compose_administ FOREIGN KEY (company_number_admin) REFERENCES public.administrator(company_number_admin) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.schedule
    ADD CONSTRAINT fk_schedule_have_master FOREIGN KEY (id_master) REFERENCES public.master(id_master) ON UPDATE RESTRICT ON DELETE RESTRICT;

ALTER TABLE ONLY public.shipment
    ADD CONSTRAINT fk_shipment_commits_supplier FOREIGN KEY (id_supplier) REFERENCES public.supplier(id_supplier) ON UPDATE RESTRICT ON DELETE RESTRICT;

COMMIT;
