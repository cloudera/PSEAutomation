# Cloudera Anywhere Cloud

![Cloudera Anywhere Cloud: hybrid by default, modular by design, sovereign by deployment](images/cloudera-anywhere-cloud.png)

## Table of contents

- [Overview](#overview)
- [Architecture](#architecture)
- [Prerequisite setup](#prerequisite-setup)
  - [AWS](#aws)
  - [Azure](#azure)
  - [Google Cloud](#google-cloud)
- [End-to-end use cases](#end-to-end-use-cases)
- [Access and setup](#access-and-setup)

## Overview

[Cloudera Anywhere Cloud](https://www.cloudera.com/products/anywhere-cloud.html) is a modular hybrid data and AI platform designed to run across public clouds, private data centers, and other environments.

This directory brings together AWC-related architecture, cloud prerequisite resources, and end-to-end use cases. More resources and use cases can be added as they become available.

> [!NOTE]
> The prerequisite projects prepare cloud infrastructure for Cloudera CSK and related deployment workflows; they do not install Anywhere Cloud itself.

## Architecture

The following diagram illustrates an example deployment, from infrastructure and orchestration through identity integration and data services. Actual components and deployment choices depend on the environment.

![Example Cloudera Anywhere Cloud architecture and deployment sequence](images/awc-architecture.png)

## Prerequisite setup

```mermaid
flowchart LR
    AWC["Cloudera Anywhere Cloud prerequisites"]
    AWC --> AWS["AWS"]
    AWC --> Azure["Azure"]
    AWC --> GCP["Google Cloud"]
```

### AWS

[terraform-cldr-csk-prereqs-aws-deployer](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-aws-deployer/tree/main) uses Terraform to prepare AWS networking, DNS, storage, IAM, and optional administration resources. See its README for configuration and deployment instructions.

### Azure

[Azure prerequisites setup](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-azure-deployer/tree/main) uses Terraform to prepare Azure networking, identity, and optional storage and administration resources. See its README for configuration and deployment instructions.

### Google Cloud

[GCP prerequisites setup](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-gcp-deployer/tree/main) uses Terraform to prepare Google Cloud networking, service accounts, and optional storage and administration resources. See its README for configuration and deployment instructions.

## End-to-end use cases

| Use case | Description |
| --- | --- |
| [Project Axon](E2EUsecaseDemo/ProjectAxon/README.md) | Bank branch analytics, from data ingestion and processing to dashboards and AI-assisted insights. |

## Access and setup

> [!IMPORTANT]
> The prerequisite links open the latest `main` branch of each private repository. GitHub access to the relevant repository is required.

To work locally, clone the chosen repository using its GitHub URL.

> [!WARNING]
> Before provisioning, review the project's README, cloud permissions, configuration, Terraform plan, costs, and credential-handling guidance.
