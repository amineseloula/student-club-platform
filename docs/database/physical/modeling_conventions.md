# Physical modeling conventions

The canonical [table catalog](table_catalog.md) preserves logical relation IDs and definitions and gives physical names and disposition. The project uses English snake_case and unquoted identifiers. Length checks apply to actual proposed SQL object names, including explicit constraint and index names. PostgreSQL identifier handling and limits are documented in its [lexical structure reference](https://www.postgresql.org/docs/17/sql-syntax-lexical.html).

| Object | Convention | Example |
| --- | --- | --- |
| Schema | Use a private ldc_ prefix and an ownership namespace. Qualify cross-schema names. | ldc_identity, ldc_finance |
| Table and column | Keep stable singular relation and attribute names from the MLD. | ldc_finance.payment_receipt.received_amount |
| Primary key | Lowercase physical constraint alias from the canonical identifier. | pk_e03 |
| Foreign key | Alias from FK, owning relation identifier and stable ordinal. | fk_re25_1 |
| Unique constraint and conditional index | Use the AK or UK alias from the source, with stable operand order. | ak_c05_1, uk_e01_1 |
| Check | Use ck_, table identifier and purpose. | ck_e01_origin |
| Non-constraint index | Use idx_ and the stable number from the catalog. | idx_16 |
| Database function | Use authorization- or command-specific action names. Optionally evaluate a pure rounding helper after authority is confirmed. | authorize_refund or round_dzd_half_even as candidates only |
| Trigger | Use trg_, table and guarded purpose. Evaluate only for a defined invariant. | trg_ledger_posting_immutable as an optional guard |
| View | Use v_ and purpose. Use versioned view definition migrations only after privileges are reviewed. | v_public_leadership |
| Reference data | Use stable business code and dated or versioned meaning. Load authorized data separately from schema and fixtures. | en, fr, ar |
| Dependence and deployment | Version table creation, FK addition, checks, indexes, approved reference rows and later grants in one reviewed history. | One structure phase and a separate cross-module FK phase |

`NO ACTION` is proposed per listed app-owned foreign key. FK updates preserve referenced immutable identifiers. Where deletion of a nullable reference is allowed, an authorized transaction can clear it explicitly while preserving required evidence. The safe default is no implicit database-generated business value. App-issued UUIDv4, explicit lifecycle state and validated authoritative instants are deliberate inputs. Null means absent or unknown under its own lifecycle. See the [data dictionary](physical_data_dictionary.md) and [key strategy](key_strategy.md).

Use precise amount domains and no floating-point accounting. Prefer bigint for queue sequence, bytes and durable counters where narrower caps are unconfirmed. An integer may be adequate for a deliberately bounded rank with a confirmed limit, but uniform bigint avoids an unnecessary cap now. Use text for reviewed identifiers and wording. PostgreSQL JSONB is available, and can be proposed for a proven flexible non-authoritative metadata envelope with a validated shape. Do not move keys, money, policy approvals, relationship facts, histories or resource authorization out of their typed columns. Prefer confirmed reference tables or scoped CHECKs to enums for evolving taxonomies. [PostgreSQL numeric types](https://www.postgresql.org/docs/17/datatype-numeric.html) · [PostgreSQL JSON types](https://www.postgresql.org/docs/17/datatype-json.html) · [Type decisions](storage_types.md)
