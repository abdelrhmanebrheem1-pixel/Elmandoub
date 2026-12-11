import { DatabaseSync } from 'node:sqlite';
import fs from 'node:fs';
import assert from 'node:assert/strict';

const db = new DatabaseSync(':memory:');
db.exec(fs.readFileSync('schema.sql', 'utf8'));
db.exec(`
INSERT INTO users(id,name,phone,pass,salt,role,commission,active)
VALUES
 (1,'Legacy Admin','01011111111','admin-hash','admin-salt','admin',70,1),
 (2,'Legacy Customer','01022222222','customer-hash','customer-salt','customer',70,1),
 (3,'Legacy Courier','01033333333','courier-hash','courier-salt','courier',65,1);
INSERT INTO sessions(token,user_id,expires) VALUES ('legacy-session',1,1999999999999);
INSERT INTO orders(id,code,customer_id,courier_id,pickup,dropoff,phone,details,fee,status)
VALUES (41,'OLD-41',2,3,'Shop','Home','01022222222','Legacy delivery',3000,'delivered');
INSERT INTO order_status_history(order_id,status,user_id) VALUES (41,'delivered',3);
INSERT INTO courier_earnings(order_id,courier_id,fee,amount,company)
VALUES (41,3,3000,1950,1050);
`);

const migration = fs.readFileSync('migrations/0002_marketplace.sql', 'utf8');
db.exec('BEGIN;\n' + migration + '\nCOMMIT;');

const users = db.prepare('SELECT id,name,phone,password_hash,password_salt,role FROM users ORDER BY id').all();
assert.equal(users.length, 3);
assert.deepEqual(users.map(u => u.role), ['admin','customer','courier']);
assert.equal(users[0].password_hash, 'admin-hash');
assert.equal(users[2].password_salt, 'courier-salt');

const session = db.prepare('SELECT token,user_id,expires,created_at,csrf_token FROM sessions').get();
assert.equal(session.token, 'legacy-session');
assert.equal(session.user_id, 1);
assert.ok(session.created_at);

const oldOrder = db.prepare('SELECT code,customer_id,courier_id,status FROM legacy_orders WHERE id=41').get();
assert.deepEqual({ ...oldOrder }, {code:'OLD-41',customer_id:2,courier_id:3,status:'delivered'});
assert.equal(db.prepare('SELECT COUNT(*) n FROM legacy_order_status_history').get().n, 1);
assert.equal(db.prepare('SELECT amount FROM legacy_courier_earnings WHERE order_id=41').get().amount, 1950);
assert.deepEqual(db.prepare('PRAGMA foreign_key_check').all(), []);
assert.ok(db.prepare("SELECT 1 FROM sqlite_master WHERE type='table' AND name='stores'").get());
const migratedSettings = Object.fromEntries(db.prepare('SELECT key,value FROM site_settings').all().map(x => [x.key,x.value]));
assert.equal(migratedSettings.delivery_fee, '3000');
assert.equal(migratedSettings.courier_commission, '70');
assert.equal(migratedSettings.legacy_title, 'خدمات التوصيل بين يديك');
assert.equal(migratedSettings.legacy_text, 'مندوب يستلم طلبك ويوصله إلى باب المستلم.');
assert.equal(migratedSettings.legacy_button, 'اطلب مندوب الآن');
assert.equal(db.prepare("SELECT COUNT(*) n FROM legacy_users").get().n, 3);
assert.equal(db.prepare("SELECT COUNT(*) n FROM legacy_orders").get().n, 1);

console.log('MARKETPLACE MIGRATION TESTS PASSED');
