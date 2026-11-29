variable "subscription_id" {
  description = "Azure subscription where Container City will be built."
  type        = string
}

variable "location" {
  description = "Azure region. Must support Container Apps and ACR Tasks (az acr build)."
  type        = string
  default     = "westeurope"
}

variable "prefix" {
  description = "Short prefix for every resource name."
  type        = string
  default     = "ccity"
}

variable "image_tag" {
  description = "Tag used for the three images. Change it to force a rebuild + new revisions."
  type        = string
  default     = "1.0.0"
}

variable "build_images" {
  description = "true = Terraform builds the images with ACR Tasks (az acr build). false = push them yourself (missions/00-build-local.ps1)."
  type        = bool
  default     = true
}

variable "heist_queue_name" {
  description = "Service Bus queue that drives the KEDA scaler of the crew."
  type        = string
  default     = "heists"
}

variable "crew_max_replicas" {
  description = "Maximum crew members KEDA can call (wanted level 5)."
  type        = number
  default     = 10
}

variable "tags" {
  type = map(string)
  default = {
    event   = "azure-cloud-labs-2026"
    session = "container-city-the-cloud-job"
  }
}
