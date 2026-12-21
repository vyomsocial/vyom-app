export function createChallengeTokens(cryptoApi?: Crypto): Promise<{
  consentToken: string;
  consentTokenHash: string;
  revocationToken: string;
  revocationTokenHash: string;
}>;

export function guardianEmailConfiguration(
  fromEmail: string | undefined,
  appUrl: string | undefined,
): {
  fromEmail: string;
  appOrigin: string;
};

export function buildGuardianConsentUrl(
  appOrigin: string,
  consentToken: string,
  revocationToken: string,
): string;

export function resultHttpStatus(result: {
  reason?: string;
} | null | undefined): number;
