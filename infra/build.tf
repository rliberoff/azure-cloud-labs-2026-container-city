############################################################
#  BUILD — images built in the cloud with ACR Tasks
#  (no local Docker needed). Disable with build_images = false
#  and push the images yourself (missions/00-build-local.ps1).
############################################################

locals {
  apps = toset(["hud", "dispatch", "crew"])

  app_dir = { for a in local.apps : a => abspath("${path.module}/../apps/${a}") }

  # Rebuild when any source file changes
  app_hash = {
    for a in local.apps : a => sha1(join("", [
      for f in sort([for p in fileset(local.app_dir[a], "**") : p if !startswith(p, "bin/") && !startswith(p, "obj/")]) :
      filesha1("${local.app_dir[a]}/${f}")
    ]))
  }

  image = { for a in local.apps : a => "${azurerm_container_registry.city.login_server}/${a}:${var.image_tag}" }
}

resource "terraform_data" "build" {
  for_each = var.build_images ? local.apps : toset([])

  triggers_replace = [
    local.app_hash[each.key],
    var.image_tag,
    azurerm_container_registry.city.id,
  ]

  provisioner "local-exec" {
    command = "az acr build --registry ${azurerm_container_registry.city.name} --image ${each.key}:${var.image_tag} ${replace(local.app_dir[each.key], "\\", "/")}"
  }
}
