{
  config,
  pkgs,
  username,
  ...
}:
let
  inherit (pkgs.stdenv.hostPlatform) isDarwin;
  homeDir = if isDarwin then "/Users/${username}" else "/home/${username}";
in
{
  # awscli2 replaces minio-client (mc), which upstream abandoned and nixpkgs
  # 26.11 marks insecure. `mc <cmd> s3/...` → `aws --profile s3 s3 <cmd> s3://...`.
  sops.secrets."minio/root/access-key" = { };
  sops.secrets."minio/root/secret-key" = { };
  sops.secrets."minio/nixbuilder/access-key" = { };
  sops.secrets."minio/nixbuilder/secret-key" = { };
  sops.secrets."minio/nixbuilder/region" = { };

  sops.templates."aws-credentials" = {
    owner = username;
    content = ''
      [s3]
      aws_access_key_id=${config.sops.placeholder."minio/root/access-key"}
      aws_secret_access_key=${config.sops.placeholder."minio/root/secret-key"}

      [nixbuilder]
      aws_access_key_id=${config.sops.placeholder."minio/nixbuilder/access-key"}
      aws_secret_access_key=${config.sops.placeholder."minio/nixbuilder/secret-key"}
    '';
    path = "${homeDir}/.aws/credentials";
  };

  sops.templates."aws-config" = {
    owner = username;
    content = ''
      [profile s3]
      endpoint_url=https://s3.meep.sh
      region=${config.sops.placeholder."minio/nixbuilder/region"}

      [profile nixbuilder]
      region=${config.sops.placeholder."minio/nixbuilder/region"}
    '';
    path = "${homeDir}/.aws/config";
  };

  environment.systemPackages = [ pkgs.awscli2 ];
}
