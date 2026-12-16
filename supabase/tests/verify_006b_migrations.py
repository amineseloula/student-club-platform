"""Offline SQL parser and manifest check. This program never opens a database."""
from pathlib import Path
import hashlib
import json
import re
import sys

from pglast import get_postgresql_version, parse_sql

ROOT = Path(__file__).resolve().parents[2]
MIGRATIONS = ROOT / 'supabase' / 'migrations'
MANIFEST = ROOT / 'docs' / 'database' / 'implementation' / '006b_migration_manifest.json'
TEST = Path(__file__).with_name('006b_structural_checks.sql')


def require(condition, message):
    if not condition:
        raise AssertionError(message)


def main():
    manifest = json.loads(MANIFEST.read_text(encoding='utf-8'))
    files = sorted(MIGRATIONS.glob('*.sql'))
    require([f.name for f in files] == manifest['migrations'], 'Migration list/order mismatch')
    require(all(re.fullmatch(r'[0-9]{14}_[a-z0-9_]+\.sql', f.name) for f in files),
            'Invalid Supabase migration filename')
    require(len({f.name.split('_', 1)[0] for f in files}) == len(files),
            'Duplicate migration version')
    require(get_postgresql_version()[0] == 17, 'Use a PostgreSQL 17 grammar parser')
    texts = {f.name: f.read_text(encoding='utf-8') for f in files}
    sql = '\n'.join(texts.values())
    allowed = {'VariableSetStmt', 'CreateSchemaStmt', 'CreateDomainStmt', 'GrantStmt',
               'AlterDefaultPrivilegesStmt', 'CreateStmt', 'AlterTableStmt', 'IndexStmt'}
    for name, value in texts.items():
        statements = parse_sql(value)
        require(len(statements) > 1, f'Empty or placeholder migration: {name}')
        require(all(type(node.stmt).__name__ in allowed for node in statements),
                f'Unexpected executable statement in {name}')
    parse_sql(TEST.read_text(encoding='utf-8'))

    model = {t['table']: t for t in manifest['tables']}
    require(len(model) == 151, 'Physical name/count mismatch')
    allowed_schemas = set(manifest['schemas'])
    schemas = re.findall(r'^CREATE SCHEMA ([a-z_]+);$', sql, re.M)
    require(len(schemas) == len(allowed_schemas) and set(schemas) == allowed_schemas,
            'Private schema mismatch')
    tables = re.findall(r'^CREATE TABLE ([a-z_]+\.[a-z_]+) \(\n(.+?)^\);$',
                        sql, re.M | re.S)
    require(len(tables) == len(model) and {t[0] for t in tables} == set(model),
            'SQL table scope differs from the canonical manifest')
    tables = dict(tables)
    positions = {name: i for i, name in enumerate(texts)}
    fk_count = 0
    index_count = 0
    for name, entry in model.items():
        require(name.partition('.')[0] in allowed_schemas, name + ' outside private scope')
        require(f'CREATE TABLE {name} (' in texts[entry['migration']], name + ' migration owner')
        block = [line.strip().rstrip(',') for line in tables[name].splitlines()]
        expected_columns = [f'{c} {typ}' + (' NOT NULL' if nn else '')
                            for c, typ, nn in entry['columns']]
        require([line for line in block if not line.startswith('CONSTRAINT ')] == expected_columns,
                name + ' column definition mismatch')
        tag = entry['id'][2:].lower()
        expected_keys = [f"CONSTRAINT pk_{tag} PRIMARY KEY ({', '.join(entry['pk'])})"]
        for i, key in enumerate(entry['alternate'], 1):
            expected_keys.append(f"CONSTRAINT ak_{tag}_{i} UNIQUE ({', '.join(key)})")
        require([line for line in block if line.startswith('CONSTRAINT ')] == expected_keys,
                name + ' key definition mismatch')
        for fk in entry['foreign_keys']:
            parent = model[fk['reference']]
            require(fk['target'] in [parent['pk']] + parent['alternate'],
                    fk['name'] + ' target is not a candidate key')
            left_types = {c: typ for c, typ, nn in entry['columns']}
            right_types = {c: typ for c, typ, nn in parent['columns']}
            require([left_types[c] for c in fk['columns']] == [right_types[c] for c in fk['target']],
                    fk['name'] + ' operand type/order mismatch')
            fragment = (f"ALTER TABLE {name} ADD CONSTRAINT {fk['name']} FOREIGN KEY"
                        f" ({', '.join(fk['columns'])}) REFERENCES {fk['reference']}"
                        f" ({', '.join(fk['target'])}) ON UPDATE NO ACTION ON DELETE NO ACTION;")
            owner = next((f for f, v in texts.items() if fragment in v), None)
            require(owner and positions[owner] > max(positions[entry['migration']],
                    positions[parent['migration']]), fk['name'] + ' FK phase/order mismatch')
            fk_count += 1
        for check, expression in entry['checks']:
            require(f'ALTER TABLE {name} ADD CONSTRAINT {check} CHECK ({expression});' in sql,
                    check + ' expression mismatch')
        for ix in entry['indexes']:
            keyword = 'UNIQUE ' if ix['unique'] else ''
            pred = (' WHERE ' + ix['predicate']) if ix['predicate'] else ''
            fragment = (f"CREATE {keyword}INDEX {ix['name']} ON {name}"
                        f" ({', '.join(ix['columns'])}){pred};")
            require(fragment in sql, ix['name'] + ' index definition mismatch')
            index_count += 1
        require(f'ALTER TABLE {name} ENABLE ROW LEVEL SECURITY;' in sql, name + ' missing RLS')
    for schema in allowed_schemas:
        for statement in (
            f'REVOKE ALL ON SCHEMA {schema} FROM PUBLIC, anon, authenticated, service_role;',
            f'REVOKE ALL ON ALL TABLES IN SCHEMA {schema} FROM PUBLIC, anon, authenticated, service_role;',
            f'ALTER DEFAULT PRIVILEGES IN SCHEMA {schema} REVOKE ALL ON TABLES FROM PUBLIC, anon, authenticated, service_role;',
        ):
            require(statement in sql, 'Missing deny safeguard: ' + statement)

    require(sql.count(' FOREIGN KEY (') == fk_count == 300, 'FK count mismatch')
    require(sum(len(t['columns']) for t in model.values()) == 930, 'Column count mismatch')
    require(len(re.findall(r'^CREATE (?:UNIQUE )?INDEX ', sql, re.M)) == index_count == 44,
            'Explicit index count mismatch')
    require(not re.search(r'(?i)sb_secret_|sb_publishable_|sbp_[a-z0-9]{15,}|postgres(?:ql)?://|eyJ[a-z0-9_-]{18,}\.eyJ|https://', sql),
            'Migration contains a connection URL or credential-like value')
    print(f'{len(files)} PostgreSQL 17 migration files and structural fixture parsed')
    print(f'{len(model)} tables, 930 columns, {fk_count} foreign keys, {index_count} explicit indexes')
    print('Manifest, dependency order, SQL scope, RLS and privilege statement checks passed')


if __name__ == '__main__':
    main()
