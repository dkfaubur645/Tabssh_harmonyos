import asset from '@ohos.security.asset';
import util from '@ohos.util';

const ALIAS_PREFIX: string = 'opentabssh.profile.';
const PASSWORD_SUFFIX: string = '.password';
const PASSPHRASE_SUFFIX: string = '.key-passphrase';

class SecureCredentialStore {
  private readonly encoder: util.TextEncoder = util.TextEncoder.create('utf-8');
  private readonly decoder: util.TextDecoder = util.TextDecoder.create('utf-8');

  savePassword(profileId: string, password: string): void {
    this.saveSecret(this.alias(profileId, PASSWORD_SUFFIX), password);
  }

  savePrivateKeyPassphrase(profileId: string, passphrase: string): void {
    this.saveSecret(this.alias(profileId, PASSPHRASE_SUFFIX), passphrase);
  }

  readPassword(profileId: string): string {
    return this.readSecret(this.alias(profileId, PASSWORD_SUFFIX));
  }

  readPrivateKeyPassphrase(profileId: string): string {
    return this.readSecret(this.alias(profileId, PASSPHRASE_SUFFIX));
  }

  removeProfile(profileId: string): void {
    this.removeSecret(this.alias(profileId, PASSWORD_SUFFIX));
    this.removeSecret(this.alias(profileId, PASSPHRASE_SUFFIX));
  }

  private alias(profileId: string, suffix: string): string {
    return ALIAS_PREFIX + profileId + suffix;
  }

  private bytes(value: string): Uint8Array {
    return this.encoder.encodeInto(value);
  }

  private saveSecret(alias: string, secret: string): void {
    if (secret.length === 0) {
      return;
    }
    const attributes: asset.AssetMap = new Map<asset.Tag, asset.Value>();
    attributes.set(asset.Tag.ALIAS, this.bytes(alias));
    attributes.set(asset.Tag.SECRET, this.bytes(secret));
    attributes.set(asset.Tag.ACCESSIBILITY, asset.Accessibility.DEVICE_UNLOCKED);
    attributes.set(asset.Tag.CONFLICT_RESOLUTION, asset.ConflictResolution.OVERWRITE);
    asset.addSync(attributes);
  }

  private readSecret(alias: string): string {
    try {
      const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      query.set(asset.Tag.ALIAS, this.bytes(alias));
      query.set(asset.Tag.RETURN_TYPE, asset.ReturnType.ALL);
      const results: Array<asset.AssetMap> = asset.querySync(query);
      if (results.length !== 1) {
        return '';
      }
      const secret: asset.Value | undefined = results[0].get(asset.Tag.SECRET);
      if (!(secret instanceof Uint8Array)) {
        return '';
      }
      return this.decoder.decode(secret, { stream: false });
    } catch (error) {
      return '';
    }
  }

  private removeSecret(alias: string): void {
    try {
      const query: asset.AssetMap = new Map<asset.Tag, asset.Value>();
      query.set(asset.Tag.ALIAS, this.bytes(alias));
      asset.removeSync(query);
    } catch (error) {
    }
  }
}

export const CredentialStore: SecureCredentialStore = new SecureCredentialStore();
