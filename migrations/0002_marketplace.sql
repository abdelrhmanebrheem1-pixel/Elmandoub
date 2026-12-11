-- Marketplace foundation migration.
-- Preserves the previous dispatch-only tables under legacy_* names.
PRAGMA defer_foreign_keys = ON;

ALTER TABLE orders RENAME TO legacy_orders;
ALTER TABLE order_status_history RENAME TO legacy_order_status_history;
ALTER TABLE courier_earnings RENAME TO legacy_courier_earnings;
ALTER TABLE users RENAME TO legacy_users;

CREATE TABLE users (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  phone TEXT NOT NULL UNIQUE,
  email TEXT UNIQUE,
  password_hash TEXT NOT NULL,
  password_salt TEXT NOT NULL,
  role TEXT NOT NULL CHECK(role IN ('admin','staff','store_owner','courier','customer')),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT INTO users (id,name,phone,password_hash,password_salt,role,active,created_at)
SELECT id,name,phone,pass,salt,role,active,CURRENT_TIMESTAMP
FROM legacy_users;

ALTER TABLE sessions ADD COLUMN csrf_token TEXT;
ALTER TABLE sessions ADD COLUMN created_at TEXT;
UPDATE sessions SET created_at = CURRENT_TIMESTAMP WHERE created_at IS NULL;

CREATE TABLE password_reset_tokens (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  token_hash TEXT NOT NULL UNIQUE,
  expires_at TEXT NOT NULL,
  used_at TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE customer_profiles (
  user_id INTEGER PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE,
  preferred_language TEXT NOT NULL DEFAULT 'ar',
  notes TEXT,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE delivery_zones (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  name TEXT NOT NULL,
  city TEXT NOT NULL,
  is_active INTEGER NOT NULL DEFAULT 1 CHECK(is_active IN (0,1)),
  fee INTEGER NOT NULL DEFAULT 3000 CHECK(fee >= 0),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE addresses (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  zone_id INTEGER REFERENCES delivery_zones(id) ON DELETE SET NULL,
  label TEXT NOT NULL DEFAULT 'المنزل',
  recipient_name TEXT NOT NULL,
  phone TEXT NOT NULL,
  city TEXT NOT NULL,
  area TEXT NOT NULL,
  street TEXT NOT NULL,
  building TEXT,
  floor TEXT,
  apartment TEXT,
  landmark TEXT,
  latitude REAL,
  longitude REAL,
  is_default INTEGER NOT NULL DEFAULT 0 CHECK(is_default IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE categories (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  parent_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  description TEXT,
  image_id TEXT REFERENCES images(id) ON DELETE SET NULL,
  sort_order INTEGER NOT NULL DEFAULT 0,
  show_home INTEGER NOT NULL DEFAULT 1 CHECK(show_home IN (0,1)),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE stores (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  owner_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  slug TEXT NOT NULL UNIQUE,
  activity_type TEXT NOT NULL,
  description TEXT,
  logo_image_id TEXT REFERENCES images(id) ON DELETE SET NULL,
  cover_image_id TEXT REFERENCES images(id) ON DELETE SET NULL,
  zone_id INTEGER REFERENCES delivery_zones(id) ON DELETE SET NULL,
  address TEXT,
  phone TEXT,
  delivery_fee INTEGER NOT NULL DEFAULT 3000 CHECK(delivery_fee >= 0),
  minimum_order INTEGER NOT NULL DEFAULT 0 CHECK(minimum_order >= 0),
  prep_minutes INTEGER NOT NULL DEFAULT 30 CHECK(prep_minutes >= 0),
  opening_time TEXT,
  closing_time TEXT,
  is_open INTEGER NOT NULL DEFAULT 1 CHECK(is_open IN (0,1)),
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  featured INTEGER NOT NULL DEFAULT 0 CHECK(featured IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE store_categories (
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  category_id INTEGER NOT NULL REFERENCES categories(id) ON DELETE CASCADE,
  PRIMARY KEY (store_id, category_id)
);

CREATE TABLE store_hours (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  weekday INTEGER NOT NULL CHECK(weekday BETWEEN 0 AND 6),
  opens_at TEXT,
  closes_at TEXT,
  closed INTEGER NOT NULL DEFAULT 0 CHECK(closed IN (0,1)),
  UNIQUE(store_id, weekday)
);

CREATE TABLE products (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  category_id INTEGER REFERENCES categories(id) ON DELETE SET NULL,
  name TEXT NOT NULL,
  slug TEXT NOT NULL,
  description TEXT,
  image_id TEXT REFERENCES images(id) ON DELETE SET NULL,
  price INTEGER NOT NULL CHECK(price >= 0),
  compare_at_price INTEGER CHECK(compare_at_price IS NULL OR compare_at_price >= price),
  stock_quantity INTEGER,
  track_stock INTEGER NOT NULL DEFAULT 0 CHECK(track_stock IN (0,1)),
  available INTEGER NOT NULL DEFAULT 1 CHECK(available IN (0,1)),
  featured INTEGER NOT NULL DEFAULT 0 CHECK(featured IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(store_id, slug)
);

CREATE TABLE product_variants (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  sku TEXT,
  price_delta INTEGER NOT NULL DEFAULT 0,
  stock_quantity INTEGER,
  available INTEGER NOT NULL DEFAULT 1 CHECK(available IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE product_options (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  required INTEGER NOT NULL DEFAULT 0 CHECK(required IN (0,1)),
  max_selections INTEGER NOT NULL DEFAULT 1 CHECK(max_selections > 0),
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE product_option_values (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  option_id INTEGER NOT NULL REFERENCES product_options(id) ON DELETE CASCADE,
  name TEXT NOT NULL,
  price_delta INTEGER NOT NULL DEFAULT 0,
  available INTEGER NOT NULL DEFAULT 1 CHECK(available IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0
);

CREATE TABLE carts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  status TEXT NOT NULL DEFAULT 'active' CHECK(status IN ('active','converted','abandoned')),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(customer_id, store_id, status)
);

CREATE TABLE cart_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  cart_id INTEGER NOT NULL REFERENCES carts(id) ON DELETE CASCADE,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  variant_id INTEGER REFERENCES product_variants(id) ON DELETE SET NULL,
  options_json TEXT NOT NULL DEFAULT '[]',
  quantity INTEGER NOT NULL CHECK(quantity > 0),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  UNIQUE(cart_id, product_id, variant_id, options_json)
);

CREATE TABLE coupons (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  code TEXT NOT NULL UNIQUE COLLATE NOCASE,
  discount_type TEXT NOT NULL CHECK(discount_type IN ('fixed','percent')),
  discount_value INTEGER NOT NULL CHECK(discount_value > 0),
  minimum_subtotal INTEGER NOT NULL DEFAULT 0 CHECK(minimum_subtotal >= 0),
  maximum_discount INTEGER,
  starts_at TEXT,
  ends_at TEXT,
  total_uses_limit INTEGER,
  per_customer_limit INTEGER,
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE coupon_stores (
  coupon_id INTEGER NOT NULL REFERENCES coupons(id) ON DELETE CASCADE,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  PRIMARY KEY(coupon_id, store_id)
);

CREATE TABLE coupon_products (
  coupon_id INTEGER NOT NULL REFERENCES coupons(id) ON DELETE CASCADE,
  product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
  PRIMARY KEY(coupon_id, product_id)
);

CREATE TABLE orders (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  public_id TEXT NOT NULL UNIQUE,
  checkout_group_id TEXT NOT NULL,
  customer_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE RESTRICT,
  assigned_driver_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  address_id INTEGER REFERENCES addresses(id) ON DELETE SET NULL,
  recipient_name TEXT NOT NULL,
  recipient_phone TEXT NOT NULL,
  delivery_address_snapshot TEXT NOT NULL,
  customer_note TEXT,
  status TEXT NOT NULL DEFAULT 'received' CHECK(status IN ('received','confirming','accepted','preparing','ready','driver_assigned','picked_up','on_the_way','delivered','cancelled')),
  payment_method TEXT NOT NULL DEFAULT 'cash' CHECK(payment_method IN ('cash')),
  payment_status TEXT NOT NULL DEFAULT 'pending' CHECK(payment_status IN ('pending','collected','refunded')),
  currency TEXT NOT NULL DEFAULT 'EGP',
  items_subtotal INTEGER NOT NULL CHECK(items_subtotal >= 0),
  delivery_fee INTEGER NOT NULL CHECK(delivery_fee >= 0),
  discount_total INTEGER NOT NULL DEFAULT 0 CHECK(discount_total >= 0),
  total_amount INTEGER NOT NULL CHECK(total_amount >= 0),
  platform_commission INTEGER NOT NULL DEFAULT 0 CHECK(platform_commission >= 0),
  store_net INTEGER NOT NULL DEFAULT 0 CHECK(store_net >= 0),
  courier_share INTEGER NOT NULL DEFAULT 0 CHECK(courier_share >= 0),
  coupon_id INTEGER REFERENCES coupons(id) ON DELETE SET NULL,
  coupon_code TEXT,
  idempotency_key TEXT NOT NULL UNIQUE,
  cancel_reason TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  delivered_at TEXT
);

CREATE TABLE order_items (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
  product_name TEXT NOT NULL,
  variant_name TEXT,
  options_snapshot TEXT NOT NULL DEFAULT '[]',
  unit_price INTEGER NOT NULL CHECK(unit_price >= 0),
  quantity INTEGER NOT NULL CHECK(quantity > 0),
  line_total INTEGER NOT NULL CHECK(line_total >= 0)
);

CREATE TABLE order_status_history (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  from_status TEXT,
  to_status TEXT NOT NULL,
  changed_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  note TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE driver_assignments (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL REFERENCES orders(id) ON DELETE CASCADE,
  driver_id INTEGER NOT NULL REFERENCES users(id) ON DELETE RESTRICT,
  assigned_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  status TEXT NOT NULL DEFAULT 'assigned' CHECK(status IN ('assigned','accepted','rejected','completed','cancelled')),
  assigned_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  responded_at TEXT,
  completed_at TEXT
);

CREATE TABLE reviews (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
  customer_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE CASCADE,
  rating INTEGER NOT NULL CHECK(rating BETWEEN 1 AND 5),
  comment TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE favorites (
  customer_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  store_id INTEGER REFERENCES stores(id) ON DELETE CASCADE,
  product_id INTEGER REFERENCES products(id) ON DELETE CASCADE,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  CHECK ((store_id IS NOT NULL AND product_id IS NULL) OR (store_id IS NULL AND product_id IS NOT NULL)),
  UNIQUE(customer_id, store_id, product_id)
);

CREATE TABLE notifications (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  title TEXT NOT NULL,
  body TEXT NOT NULL,
  kind TEXT NOT NULL,
  entity_type TEXT,
  entity_id INTEGER,
  read_at TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE support_tickets (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  customer_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  order_id INTEGER REFERENCES orders(id) ON DELETE SET NULL,
  subject TEXT NOT NULL,
  message TEXT NOT NULL,
  status TEXT NOT NULL DEFAULT 'open' CHECK(status IN ('open','in_progress','resolved','closed')),
  assigned_to INTEGER REFERENCES users(id) ON DELETE SET NULL,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE store_sales (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  order_id INTEGER NOT NULL UNIQUE REFERENCES orders(id) ON DELETE CASCADE,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE RESTRICT,
  gross_amount INTEGER NOT NULL,
  discount_amount INTEGER NOT NULL DEFAULT 0,
  commission_amount INTEGER NOT NULL DEFAULT 0,
  net_amount INTEGER NOT NULL,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE settlements (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  store_id INTEGER NOT NULL REFERENCES stores(id) ON DELETE RESTRICT,
  period_start TEXT NOT NULL,
  period_end TEXT NOT NULL,
  gross_amount INTEGER NOT NULL DEFAULT 0,
  commission_amount INTEGER NOT NULL DEFAULT 0,
  net_amount INTEGER NOT NULL DEFAULT 0,
  status TEXT NOT NULL DEFAULT 'pending' CHECK(status IN ('pending','paid','cancelled')),
  paid_at TEXT,
  reference TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE admin_roles (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  user_id INTEGER NOT NULL REFERENCES users(id) ON DELETE CASCADE,
  permission TEXT NOT NULL,
  UNIQUE(user_id, permission)
);

CREATE TABLE audit_logs (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  actor_user_id INTEGER REFERENCES users(id) ON DELETE SET NULL,
  action TEXT NOT NULL,
  entity_type TEXT NOT NULL,
  entity_id TEXT,
  before_json TEXT,
  after_json TEXT,
  ip_address TEXT,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE site_settings (
  key TEXT PRIMARY KEY,
  value TEXT NOT NULL,
  updated_by INTEGER REFERENCES users(id) ON DELETE SET NULL,
  updated_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

INSERT OR IGNORE INTO site_settings(key,value) VALUES
 ('brand_name','المندوب – FAST DELIVERY'),
 ('brand_slogan','كل اللي تحتاجه، لحد بابك'),
 ('primary_color','#F59E0B'),
 ('delivery_fee','3000'),
 ('courier_commission','70'),
 ('currency','EGP');

CREATE TABLE banners (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  title TEXT NOT NULL,
  subtitle TEXT,
  image_id TEXT REFERENCES images(id) ON DELETE SET NULL,
  target_type TEXT NOT NULL DEFAULT 'none' CHECK(target_type IN ('none','store','category','coupon')),
  target_id INTEGER,
  starts_at TEXT,
  ends_at TEXT,
  active INTEGER NOT NULL DEFAULT 1 CHECK(active IN (0,1)),
  sort_order INTEGER NOT NULL DEFAULT 0,
  created_at TEXT NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE INDEX idx_users_role_active ON users(role, active);
CREATE INDEX idx_addresses_customer ON addresses(customer_id, is_default);
CREATE INDEX idx_stores_active_zone ON stores(active, zone_id, is_open);
CREATE INDEX idx_stores_owner ON stores(owner_user_id);
CREATE INDEX idx_products_store_available ON products(store_id, available, sort_order);
CREATE INDEX idx_products_category ON products(category_id, available);
CREATE INDEX idx_cart_customer_status ON carts(customer_id, status);
CREATE INDEX idx_cart_items_cart ON cart_items(cart_id);
CREATE INDEX idx_orders_customer_created ON orders(customer_id, created_at DESC);
CREATE INDEX idx_orders_store_status ON orders(store_id, status, created_at DESC);
CREATE INDEX idx_orders_driver_status ON orders(assigned_driver_id, status);
CREATE INDEX idx_orders_group ON orders(checkout_group_id);
CREATE INDEX idx_order_history_order ON order_status_history(order_id, created_at);
CREATE INDEX idx_driver_assignments_driver ON driver_assignments(driver_id, status);
CREATE INDEX idx_notifications_user_unread ON notifications(user_id, read_at, created_at DESC);
CREATE INDEX idx_coupons_active_dates ON coupons(active, starts_at, ends_at);
CREATE INDEX idx_audit_logs_actor_date ON audit_logs(actor_user_id, created_at DESC);
CREATE INDEX idx_support_tickets_status ON support_tickets(status, created_at DESC);

-- Preserve the legacy public-site settings and carry forward the existing fee/commission.
INSERT OR REPLACE INTO site_settings(key,value)
SELECT CASE key
  WHEN 'fee' THEN 'delivery_fee'
  WHEN 'commission' THEN 'courier_commission'
  WHEN 'title' THEN 'legacy_title'
  WHEN 'text' THEN 'legacy_text'
  WHEN 'button' THEN 'legacy_button'
  ELSE 'legacy_' || key
END, value
FROM website_settings;
