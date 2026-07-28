# IQ-Graph

**Information quality assessment for industrial P&IDs.** Upload a P&ID, IQ-Graph extracts the tags, builds a knowledge graph of equipment/instrument/line relationships, and scores the extracted data against CFIHOS/ISA-S5.1-style information quality rules — naming conformance, completeness against the line list, and cross-document consistency — so engineering teams know not just what their P&ID says, but whether it can be trusted.

This isn't a general P&ID digitization demo. It's a narrower, more defensible claim: given a P&ID and a line list, catch the specific, explainable data quality defects that cost EPC/digital-twin teams rework — a mistagged valve, an undocumented line endpoint, a tag that only exists in one of your two source documents.

## Why this project exists

Built by a piping design engineer (PDMS, AutoCAD, COMOS, Navisworks — 5+ years across onshore oil & gas and refinery projects) with a Master's in Information Quality (University of Arkansas at Little Rock) and 2+ years of production software engineering experience. The gap this project targets — formal information quality assessment applied to EPC handover data — sits exactly at that intersection, and is a real, named problem in the industry: CFIHOS and ISO 15926 exist specifically because engineering data quality at handover is a chronic, expensive failure point.

## What it actually does (MVP scope)

1. **Upload** a P&ID image and an optional line list CSV.
2. **Extract** tags via Tesseract OCR + CFIHOS/ISA-S5.1-style regex parsing (`PidExtractorService`) — classifies each tag as equipment, valve, instrument, or a line number, and separately flags tag-shaped text that fails the naming convention instead of silently dropping it.
3. **Score** the extraction against the line list (`IqRuleEngineService`) across four Information Quality dimensions (Wang & Strong): conformance (naming standard), completeness (every tag has a documented connection), consistency (line list and P&ID agree on what exists), and traceability (what hasn't been cross-checked yet, and why).
4. **Graph** the result into Neo4j (`Neo4jSyncService`) as `(:Tag)-[:CONNECTS_VIA]->(:Tag)`, and answer connectivity/impact questions via graph traversal (`GraphQueryService`) — "what's connected to XV-220," "what's downstream of XV-220 if it closes."

Deliberately excluded from this MVP: vendor documents, maintenance records, multi-document cross-referencing, and an instrument index (instrument tags are currently flagged "not yet cross-checked" rather than validated — see `instrument_index_not_ingested` in the rule engine). Scoping down to "P&ID + line list, scored correctly" before expanding was a deliberate choice over building a wider, shallower demo.

## How this was actually built (and verified)

The extraction regex and OCR settings (2x upscale, `--psm 6`) and the IQ rules were prototyped and run standalone against a real image *before* being wired into the Rails app — see [`prototyping/`](./prototyping). That's not incidental: it means the core logic was verified against actual OCR output and actual rule-engine output, not just written and assumed correct. `prototyping/integration_check.rb` runs both services together against fakes of the ActiveRecord surface, so the exact code that ships in `backend/app/services/` was exercised end-to-end without needing a live Postgres/Neo4j to do it.

`backend/spec/services/` has the corresponding RSpec suite once you have Rails running for real.

## Architecture

```
                    ┌─────────────┐        upload P&ID + line list
   Next.js  ───────▶│  Rails API   │◀───────────────────────────────
  (frontend)        │ (api_only)   │
                    └──────┬───────┘
                           │
              ┌────────────┼─────────────┐
              ▼            ▼              ▼
      PidExtractorService  IqRuleEngineService  Neo4jSyncService
      (Tesseract OCR +     (CFIHOS/ISO-15926-    (pushes tags +
       regex tag parsing)   style rule checks)     line connectivity
              │                    │                as a graph)
              ▼                    ▼                    │
         ┌─────────────────────────────┐                ▼
         │   PostgreSQL (system of      │        ┌──────────────┐
         │   record: documents, tags,   │        │    Neo4j      │
         │   line list, quality issues) │        │ (traversal:   │
         └───────────────────────────────┘        │  GraphQueryService
                                                    │  answers      │
                                                    │  connectivity/│
                                                    │  impact Qs)   │
                                                    └──────────────┘
```

Postgres is the system of record — simple, transactional, easy to reason about. Neo4j is a derived view optimized for multi-hop traversal and can always be rebuilt from Postgres.

## Running it

Requires Ruby 3.2+, Node 18+, and Docker (for Postgres + Neo4j).

```bash
# 1. Start Postgres + Neo4j
docker compose up -d

# 2. Backend
cd backend
bundle install
cp .env.example .env            # adjust if you changed docker-compose ports/creds
bin/rails db:create db:migrate
bin/rails server -p 3001

# 3. Frontend (separate terminal)
cd frontend
npm install
cp .env.local.example .env.local
npm run dev                     # http://localhost:3000
```

Then open http://localhost:3000, upload `testdata/sample_pid_1001.png` with `testdata/line_list_1001.csv`, and you should see a quality score with 5 flagged issues (one naming violation, one incomplete line list entry, three "instrument not yet cross-checked" info notes) — matching exactly what `prototyping/integration_check.rb` produces when run standalone.

### Running the tests

```bash
cd backend && bundle exec rspec
cd frontend && npm run build   # verifies the app compiles cleanly
```

## Test data

`testdata/sample_pid_1001.png` is a synthetic P&ID generated by `testdata/generate_pid.py` — not a real project drawing (for obvious confidentiality reasons), but built with the same tag conventions as a real one, and with intentional defects seeded in on purpose: a non-conformant tag (`xv221` instead of `XV-221`), a line list entry with a missing endpoint, and instrument tags with no instrument index to cross-check against. The point isn't a clean demo — it's a demo where the quality engine actually has something real to catch.

## Beyond the MVP

The natural next steps, roughly in the order they'd add the most value: (1) an instrument index ingestion path so instrument tags get validated instead of just flagged informational; (2) swapping the regex-based extractor for a vision-LLM pass on scanned/hand-marked drawings, where OCR alone breaks down; (3) a GraphRAG layer on top of `GraphQueryService` for open-ended natural language questions instead of the current keyword-matched query templates; (4) multi-document cross-referencing (P&ID + line list + equipment register + vendor datasheets) instead of just P&ID + line list.

## Tech stack

Rails 7.1 (API-only) · PostgreSQL · Neo4j · Next.js 14 · Tesseract OCR · `neo4j-ruby-driver`

---

Built by Vejendla Swetha Akash — piping design engineer turned software engineer, M.S. Information Quality (University of Arkansas at Little Rock).
