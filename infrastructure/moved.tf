# These modules became optional (count), which changes their address in state.
# Without these blocks Terraform would destroy and recreate the live site.
# Keep them until the change has been applied.

moved {
  from = module.compute.aws_ecr_repository.app
  to   = module.registry.aws_ecr_repository.app
}

moved {
  from = module.networking
  to   = module.networking[0]
}

moved {
  from = module.compute
  to   = module.compute[0]
}

moved {
  from = module.secrets
  to   = module.secrets[0]
}
