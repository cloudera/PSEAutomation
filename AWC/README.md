# Cloudera Anywhere Cloud

[Cloudera Anywhere Cloud](https://www.cloudera.com/products/anywhere-cloud.html) is a modular hybrid data and AI platform designed to run across public clouds, private data centers, and other environments. The projects below prepare cloud infrastructure for Cloudera CSK and related deployment workflows; they do not install Anywhere Cloud itself.

![Cloudera Anywhere Cloud: hybrid by default, modular by design, sovereign by deployment](cloudera-anywhere-cloud.png)

```mermaid
flowchart LR
    AWC["Cloudera Anywhere Cloud prerequisites"]
    AWC --> AWS["AWS"]
    AWC --> Azure["Azure"]
    AWC --> GCP["Google Cloud"]
```

## Prerequisite setup

### AWS

[AWS prerequisites setup](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-deployer/tree/main) uses Terraform to prepare AWS networking, DNS, storage, IAM, and optional administration resources. See its README for configuration and deployment instructions.

### Azure

[Azure prerequisites setup](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-azure-deployer/tree/main) uses Terraform to prepare Azure networking, identity, and optional storage and administration resources. See its README for configuration and deployment instructions.

### Google Cloud

[GCP prerequisites setup](https://github.com/kuldeepsahu1105/terraform-cldr-csk-prereqs-gcp-deployer/tree/main) uses Terraform to prepare Google Cloud networking, service accounts, and optional storage and administration resources. See its README for configuration and deployment instructions.

## Access and setup

These links open the latest `main` branch of each private repository. GitHub access to the relevant repository is required.

To work locally, clone the chosen repository using its GitHub URL. Review its README, cloud permissions, configuration, Terraform plan, costs, and credential-handling guidance before provisioning.
