/*
================================================================================
  AI_CLASSIFY - Snowflake Cortex AI Function
================================================================================

  What is AI_CLASSIFY?
  --------------------
  Classify text, images and documents into your own categories - with plain SQL.

  What it does
  ------------
  Built-in Cortex AI function - no model training, no setup.
    1. You supply the input + a list of categories.
    2. Returns a VARIANT (JSON) with the chosen label(s),
       e.g. {"labels": ["billing"]}
    3. Works on TEXT, IMAGES and DOCUMENTS (PDF).
    4. Optional config: label descriptions, multi-label output,
       task description and few-shot examples.

  Syntax
  ------
    AI_CLASSIFY(<input>, [<categories>] [, <config>])

================================================================================
*/


-- =============================================================================
-- Setup: sample support tickets table
-- =============================================================================

USE DATABASE cortex_ai_functionsdb;
USE SCHEMA cortex_ai_functionsdb.raw;

CREATE OR REPLACE TABLE support_tickets AS
SELECT
    column1 AS ticket_id,
    column2 AS ticket_text
FROM VALUES
    (1, 'I was charged twice for my subscription this month'),
    (2, 'The mobile app crashes every time I open the settings page'),
    (3, 'I forgot my password and the reset email never arrives'),
    (4, 'Please refund my last payment, I cancelled before renewal'),
    (5, 'Getting error 500 when uploading files larger than 10MB'),
    (6, 'How do I change the email address on my profile?'),
    (7, 'My invoice shows the wrong amount and the app freezes on checkout'),
    (8, 'Two-factor login code is not working on my new phone');


-- =============================================================================
-- Scenario 1: Basic single-label classification
-- Returns a VARIANT such as {"labels": ["billing"]}
-- =============================================================================

SELECT
    ticket_id,
    ticket_text,
    AI_CLASSIFY(
        ticket_text,
        ['billing', 'technical', 'account']
    ):labels[0]::STRING AS category
FROM support_tickets
ORDER BY category;


-- =============================================================================
-- Scenario 2: Labels with descriptions
-- =============================================================================

SELECT
    ticket_id,
    ticket_text,
    AI_CLASSIFY(
        ticket_text,
        [
            {'label': 'billing',   'description': 'payments, charges, refunds, invoices'},
            {'label': 'technical', 'description': 'bugs, crashes, errors, performance'},
            {'label': 'account',   'description': 'login, password, profile, security settings'}
        ]
    ):labels[0]::STRING AS category
FROM support_tickets;


-- =============================================================================
-- Scenario 3: Multi-label classification
-- Ticket 7 should get both 'billing' and 'technical'
-- =============================================================================

SELECT
    ticket_id,
    ticket_text,
    AI_CLASSIFY(
        ticket_text,
        ['billing', 'technical', 'account'],
        {'output_mode': 'multi'}
    ):labels AS categories
FROM support_tickets;


-- =============================================================================
-- Scenario 4: Task description + few-shot examples
-- =============================================================================

SELECT
    ticket_id,
    ticket_text,
    AI_CLASSIFY(
        ticket_text,
        ['billing', 'technical', 'account'],
        {
            'task_description': 'Classify customer support tickets by the team that should handle them',
            'examples': [
                {
                    'input': 'I was refunded the wrong amount',
                    'labels': ['billing'],
                    'explanation': 'Refunds are handled by the billing team'
                },
                {
                    'input': 'Cannot log in after changing my phone',
                    'labels': ['account'],
                    'explanation': 'Login and authentication issues belong to the account team'
                }
            ]
        }
    ):labels[0]::STRING AS category
FROM support_tickets;


-- =============================================================================
-- Scenario 5: Image classification
-- Upload product images to the stage before running the query
-- =============================================================================

CREATE OR REPLACE STAGE cortex_ai_functionsdb.raw.image_stage1
    DIRECTORY = (ENABLE = TRUE)
    ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE');

ALTER STAGE cortex_ai_functionsdb.raw.image_stage1 REFRESH;

LIST @cortex_ai_functionsdb.raw.image_stage1;

SELECT
    relative_path,
    AI_CLASSIFY(
        TO_FILE('@cortex_ai_functionsdb.raw.image_stage1', relative_path),
        ['damaged', 'not damaged']
    ):labels[0]::STRING AS condition
FROM DIRECTORY(@cortex_ai_functionsdb.raw.image_stage1)
ORDER BY relative_path;


-- =============================================================================
-- Scenario 6: Document (PDF) classification
-- 6 sample PDFs (2 invoices, 2 contracts, 2 resumes) were uploaded to this stage
-- =============================================================================

CREATE OR REPLACE STAGE cortex_ai_functionsdb.raw.doc_stage1
    DIRECTORY = (ENABLE = TRUE)
    ENCRYPTION = (TYPE = 'SNOWFLAKE_SSE');

ALTER STAGE cortex_ai_functionsdb.raw.doc_stage1 REFRESH;

-- 6a: Direct document input (preview; single-label only, no few-shot examples)
SELECT
    relative_path,
    AI_CLASSIFY(
        TO_FILE('@cortex_ai_functionsdb.raw.doc_stage1', relative_path),
        ['invoice', 'contract', 'resume']
    ):labels[0]::STRING AS doc_type
FROM DIRECTORY(@cortex_ai_functionsdb.raw.doc_stage1)
ORDER BY relative_path;
