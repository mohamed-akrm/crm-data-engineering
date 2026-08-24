# CRM Data Engineering Pipeline

## Project Overview
This project demonstrates an end-to-end Data Engineering pipeline for a CRM system. It follows a discovery-first approach, starting with raw operational data and progressing through structural discovery, data profiling, and automated ETL processing.

## Architecture & Tech Stack
* **Language:** Python, SQL
* **Data Processing:** pandas
* **Cloud Platform:** Azure (Data Factory, Synapse Serverless, Azure SQL) - *Implementation in progress*
* **Architecture:** Medallion Architecture (Bronze, Silver, Gold)

## Repository Structure
* `data/`: Local storage for data intake (Ignored via .gitignore, directories preserved).
* `scripts/`: Python scripts for data profiling and transformation.
* `sql/`: SQL scripts for staging and modeling.
* `docs/`: Architecture decisions, data discovery logs, and work items.

## Current Status
- [x] File Intake & Integrity Validation
- [x] Structural Data Discovery
- [x] Data Profiling & Business Inference
- [ ] OLTP & OLAP Modeling
- [ ] Azure Pipeline Implementation