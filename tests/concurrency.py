from concurrent.futures import ThreadPoolExecutor
import sys
from time import monotonic, sleep

import psycopg


def losing_checkout(conn):
    try:
        return conn.execute('SELECT shop.confirm_order(9102)').fetchone()[0]
    except psycopg.errors.RaiseException as error:
        if not error.diag.message_primary.startswith('Недостаточно товара 6'):
            raise
        return error.diag.message_primary
    finally:
        conn.rollback()


def check(dsn):
    with psycopg.connect(dsn, autocommit=True) as observer:
        with observer.transaction():
            observer.execute('INSERT INTO shop.orders (order_id, customer_id) VALUES (9101, 1), (9102, 2)')
            observer.execute('INSERT INTO shop.order_items VALUES (9101, 6, 1, 3990), (9102, 6, 1, 3990)')
            observer.execute('''
                INSERT INTO shop.payments (payment_id, order_id, method_id, amount, status)
                VALUES (9101, 9101, 1, 3990, 'captured'), (9102, 9102, 1, 3990, 'captured')
                ''')
            observer.execute('UPDATE shop.inventory SET on_hand = 1 WHERE product_id = 6')

        with psycopg.connect(dsn) as first, psycopg.connect(dsn) as second:
            first.execute('SET TRANSACTION ISOLATION LEVEL READ COMMITTED')
            second.execute('SET TRANSACTION ISOLATION LEVEL READ COMMITTED')
            second.execute("SET LOCAL statement_timeout = '10s'")
            if first.execute('SELECT shop.confirm_order(9101)').fetchone() != (True,):
                raise RuntimeError('Первый заказ не подтвержден.')
            with ThreadPoolExecutor(max_workers=1) as pool:
                pending = pool.submit(losing_checkout, second)
                try:
                    deadline = monotonic() + 5
                    while monotonic() < deadline:
                        blockers = observer.execute('SELECT pg_blocking_pids(%s)', (second.info.backend_pid,)).fetchone()[0]
                        if first.info.backend_pid in blockers:
                            break
                        if pending.done():
                            raise RuntimeError(f'Второй заказ не дождался блокировки: {pending.result()}')
                        sleep(0.05)
                    else:
                        raise RuntimeError('Не зафиксировано ожидание блокировки.')
                    print('Second transaction is blocked by the first transaction.')
                    first.commit()
                finally:
                    first.rollback()
                print(pending.result(timeout=12))

        rows = observer.execute('''
            SELECT order_id, status FROM shop.orders WHERE order_id IN (9101, 9102) ORDER BY order_id
            ''').fetchall()
        stock = observer.execute('SELECT on_hand FROM shop.inventory WHERE product_id = 6').fetchone()[0]
        movements = observer.execute('''
            SELECT order_id FROM shop.stock_movements WHERE order_id IN (9101, 9102) ORDER BY order_id
            ''').fetchall()
        if rows != [(9101, 'confirmed'), (9102, 'draft')] or stock != 0 or movements != [(9101,)]:
            raise RuntimeError((rows, stock, movements))
        print('OK: one confirmed order, one movement, final stock 0.')


if __name__ == '__main__':
    if len(sys.argv) != 2:
        raise SystemExit('python tests/concurrency.py "dbname=electronics_concurrency"')
    check(sys.argv[1])
