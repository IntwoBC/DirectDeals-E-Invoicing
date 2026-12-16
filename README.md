# DirectDeals-E-Invoicing

Business Central extension (publisher **Intwo**, app `DirectDealsE-Invoicing`) that sends Direct Deals' posted sales invoices and credit memos to the UAE FTA through the accredited service provider **Infinite** (REST/JSON, PINT AE).

---

## 1. End-to-end flow

```mermaid
flowchart TD
    A[Post Sales Invoice / Credit Memo] --> B{Number starts with<br/>PSI / SR?}
    B -- No --> X[Send to FTA = No<br/>Status blank - never sent]
    B -- Yes --> C{E-invoicing active?<br/>Go-Live / Test Start Date}
    C -- No --> Y[Send to FTA = Yes<br/>Status blank]
    C -- Yes --> D[Send to FTA = Yes<br/>Status = Open]
    D --> E[Job Queue SEND<br/>every minute]
    E --> F{Validator OK?}
    F -- No --> G[Status = Error<br/>errors in Log Entries]
    F -- Yes --> H[Build JSON and POST to Infinite]
    H --> I{HTTP response}
    I -- 202 / 302 --> J[Status = In Progress]
    I -- 400 --> K[Status = Failed]
    I -- 401 / 403 --> G
    I -- timeout / 408 / 429 / 5xx --> L[Status = Open<br/>technical retry]
    L --> E
    J --> M[Job Queue REPORT<br/>polls Infinite]
    M --> N{Report}
    N -- DELIVERED --> O[Status = Processed]
    N -- FAILED --> K
    G --> P[Fix data, then Revalidate E-Invoice]
    K --> P
    P --> D
```

Every step writes an entry in **E-Invoice Log Entries** (each attempt is a new entry; nothing is overwritten except the single Preview entry per document).

---

## 2. Setup (E-Invoice Setup page)

Fields are locked; click **Edit Settings** to change them and **Done Editing** to lock them again.

| Area | Fields |
|---|---|
| Environment | Environment (UAT / STAGE / PROD), Go-Live Date, Test Start Date (only outside PROD) |
| Connection | Base URL (no trailing slash), Client ID, Client Secret, API paths, timeout, batch sizes, Max Technical Retries |
| JSON | Sales Product G/L, VAT Clause for AE (VAT 0), VAT Clause for Export (VAT 0) |

Actions: **Test Connection** (asks Infinite for a new token), **Create Job Queue Entries**, **Job Queue Entries**.

**When is e-invoicing active?**

| Environment | Active when |
|---|---|
| PROD | The document's **Posting Date** is on or after the **Go-Live Date** |
| UAT / STAGE | **Today** is on or after the **Test Start Date** (and not after the Go-Live Date, if set) |

---

## 3. Posting (codeunit 50110)

Posting is **never blocked** by e-invoicing. After a sales document is posted:

1. **Send to FTA** is ticked when the posted number starts with the hard-coded prefix: **PSI** (invoices) or **SR** (credit memos).
2. If Send to FTA is ticked and e-invoicing is active, **E-Invoice Status = Open**.
3. Credit memos without **Applies-to Doc. No.** get **Invoice Reference** filled from the Sales Order Staging (see section 6).

Send to FTA and Invoice Reference can be changed later with **Update Document** on the posted document.

---

## 4. Sending (Job Queue SEND)

Job queue entry **I2I Send E-Invoices** (codeunit 50107, parameter `SEND`, every minute):

1. Picks posted invoices and credit memos with **Send to FTA = Yes**, **Status = Open** and an active posting date.
2. Runs the **Validator** (TRN, addresses, emirate, VAT setup, unit of measure, HS code, original invoice, ...). Problems → **Error** with the list in the log.
3. Builds the **JSON** (codeunit 50150 JSON Builder) and posts it to Infinite.
4. Handles the response:

| HTTP | Result |
|---|---|
| 202 | In Progress (accepted, transmission ID saved) |
| 302 | In Progress (same Client Transmission ID already received) |
| 400 | Failed (rejected as invalid) |
| 401 / 403 | Error (authorization) |
| 0 / 408 / 429 / 5xx | Open again for a technical retry (same Client Transmission ID), up to Max Technical Retries; then Error |

---

## 5. Reports (Job Queue REPORT)

Job queue entry **I2I Retrieve E-Invoice Reports** (parameter `REPORT`):

1. Polls the Infinite events queue for reports (reports usually arrive within ~15 minutes).
2. Matches each report to the document by **Client Transmission ID** (fallback Correlation ID).
3. **DELIVERED → Processed**, **FAILED → Failed**, anything else → Error. The report is saved as its own log entry.
4. Acknowledges the report at Infinite (DELETE by Event ID). There is **no API to delete a submitted document**; corrections are done with a credit note.

---

## 6. JSON rules

**Goods or service per line**

| Line | ItemCategory | Item data from |
|---|---|---|
| Type = Item | G | The line's item |
| G/L Account = Sales Product G/L and Description 2 = an existing (non-service) item | G | The item in Description 2 (unit of measure, HS code) |
| Any other G/L Account | S | Unit of measure C62 when blank |

**Customer data:** the document value is used first; when it is blank (or invalid for TRN, country, emirate, payment method, payment terms) the customer card value is used.

**UAE and non-UAE buyers**

- UAE buyer: valid TRN required; State = emirate code (AUH, DXB, SHJ, AJM, UAQ, RAK, FUJ).
- Non-UAE buyer: no TRN sent; **City is sent as State**.
- Export (non-UAE buyer with 0% VAT): TransactionType `00000001` and a Delivery address (Ship-to, City as State).

**Credit memos:** PrecedingInvoiceReference comes from
1. Applies-to Doc. No., else
2. Invoice Reference, else
3. Sales Order Staging (table 50020, other extension, read with RecordRef - no dependency): OrderNo = credit memo SOMS Order No., statusId 23 (blank/0 for Virtual SO), Posted BC Document No. starting with PSI, last entry.

**VAT breakdown:** one row per VAT Identifier and rate from BC's VAT totals; categories used only on zero-value lines get an extra row with 0 amounts. VAT 0 rows carry the VAT clause from E-Invoice Setup.

Full field list: see the Excel *E-Invoice Mandatory Fields*.

---

## 7. Status meanings

| Status | Meaning | What to do |
|---|---|---|
| (blank) | Not an FTA document, or posted before go-live | Nothing |
| Open | Waiting for the SEND job | Wait, or Process E-Invoice Now (test only) |
| In Progress | Accepted by Infinite, waiting for the report | Wait, or Check E-Invoice Report |
| Processed | Report DELIVERED | Done |
| Failed | Rejected by Infinite or the FTA | Fix data, Revalidate E-Invoice |
| Error | Problem on the BC side (validation, setup, authorization) | Fix data or setup, Revalidate E-Invoice |

---

## 8. Where users work

| Page | Actions (Home tab) |
|---|---|
| Business Manager Role Center | E-Invoice tiles and chart; E-Invoice menu: Setup, Log Entries, Job Queue Entries |
| Posted Sales Invoice / Credit Memo | Revalidate, Log Entries, Preview, Check Report; test only: Process Now, Reset to Open, Export JSON |
| Posted Sales Invoices / Credit Memos lists | Revalidate (multiple), Get Invoice Reference (credit memos), E-Invoice views |
| Sales Order / Sales Invoice | Validate E-Invoice (check before posting, does not block) |
| E-Invoice Preview | Header, parties, lines and tax summary with JSON names, errors, View JSON |

Test-only actions are hidden when the Environment is PROD.

---

## 9. Objects

| Type | ID | Name |
|---|---|---|
| Table | 50100 | I2I E-Invoice Setup |
| Table | 50101 | I2I E-Invoice Log Entry |
| Table | 50102 / 50103 | I2I E-Inv. Preview Header / Line (temporary) |
| Table | 50104 | I2I E-Invoice Cue |
| Codeunit | 50150 | I2I E-Inv. JSON Builder (file Cod50100) |
| Codeunit | 50102 | I2I E-Invoice Sender |
| Codeunit | 50103 | I2I E-Invoice Validator |
| Codeunit | 50104 | I2I E-Invoice Log Mgt. |
| Codeunit | 50105 | I2I E-Invoice Doc. Processor |
| Codeunit | 50106 | I2I E-Invoice Report Job |
| Codeunit | 50107 | I2I E-Invoice Job Queue Runner |
| Codeunit | 50108 | I2I E-Invoice Job Queue Create |
| Codeunit | 50109 | I2I E-Invoice API Client |
| Codeunit | 50110 | I2I E-Invoice Post Validator (posting and Update Document subscribers) |
| Codeunit | 50111 | I2I E-Inv. Preview Mgt. |
| Codeunit | 50112 | I2I E-Inv. Invoice Reference |
| Pages | 50100-50107 | Setup, Log Entries, Payload Viewer, Preview (+ lines, tax), Activities, Status Chart |
| Page ext. | 50100-50108 | Posted invoice / credit memo (cards, lists, update pages), Sales Order, Sales Invoice, Role Center |
| Table ext. | 50100 / 50101 | E-Invoice Status, Send to FTA, Invoice Reference on posted headers |

---

## 10. Testing notes

- Use **UAT** with a **Test Start Date**; documents are then active regardless of posting date.
- Use **Preview**, **Export JSON** and **Process E-Invoice Now** on a posted document to test one document.
- Publishing after removing fields needs `"schemaUpdateMode": "ForceSync"` in `launch.json`.
- The seller TRN in Company Information must be registered on the Infinite account (otherwise `DOCUMENT_SENDER_NOT_ALLOWED`).
