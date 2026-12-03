# Cloudera Anywhere Cloud

[Cloudera Anywhere Cloud](https://www.cloudera.com/products/anywhere-cloud.html) is a modular hybrid data and AI platform designed to run across public clouds, private data centers, and other environments. The projects below prepare cloud infrastructure for Cloudera CSK and related deployment workflows; they do not install Anywhere Cloud itself.

[View the Cloudera Anywhere Cloud product image and overview](https://www.cloudera.com/products/anywhere-cloud.html).

```mermaid
flowchart LR
    AWC["Cloudera Anywhere Cloud prerequisites"]
    AWC --> AWS["AWS"]
    AWC --> Azure["Azure"]
    AWC --> GCP["Google Cloud"]
```

## Prerequisite setup

### AWS

[AWS prerequisites setup](AWS_Prerequisites_setup/) uses Terraform to prepare AWS networking, DNS, storage, IAM, and optional administration resources. See its README for configuration and deployment instructions.

### Azure

[Azure prerequisites setup](Azure_Prerequisites_setup/) uses Terraform to prepare Azure networking, identity, and optional storage and administration resources. See its README for configuration and deployment instructions.

### Google Cloud

[GCP prerequisites setup](GCP_Prerequisites_setup/) uses Terraform to prepare Google Cloud networking, service accounts, and optional storage and administration resources. See its README for configuration and deployment instructions.

## Initialize the submodules

These are private repositories. Configure GitHub credentials with access to all three before cloning or initializing them.

For a new clone, initialize the submodules during cloning:

```bash
git clone --recurse-submodules https://github.com/cloudera/PSEAutomation.git
cd PSEAutomation
```

For an existing clone, run this from the `PSEAutomation` repository root:

```bash
git submodule update --init --recursive
```

The directories under `AWC/` will then contain the respective repository files. Verify their checked-out commits with:

```bash
git submodule status
```

Each submodule is pinned to a specific commit; the initialization command checks out those recorded commits rather than the latest branch tips. Review its README, cloud permissions, configuration, Terraform plan, costs, and credential-handling guidance before provisioning.
