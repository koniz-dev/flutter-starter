# Security

Security audit, implementation guides, and checklists for the Flutter Starter app.

## Documentation

1. **[Audit Report](./audit.md)** - Comprehensive security assessment and recommendations
2. **[Implementation Guide](./implementation.md)** - In-repo hardening steps (shorter) + links to blueprints
3. **[Security blueprints](./blueprints.md)** - Optional session / GDPR templates not shipped in `lib/`
4. **[Checklist](./checklist.md)** - Quick reference checklist for security hardening

## Quick Start

New to security? Start here:

1. Read the [Audit Report](./audit.md) to understand current security posture
2. Review the [Checklist](./checklist.md) for prioritized tasks
3. Follow the [Implementation Guide](./implementation.md); use [Blueprints](./blueprints.md) for long optional samples

## Overview

This security documentation covers five critical security domains:

1. **Authentication & Authorization** - Token management, session handling
2. **Data Protection** - Encryption, secure storage, SSL pinning (implemented)
3. **Code Security** - Obfuscation, signing, anti-tampering
4. **Platform Security** - Android, iOS, and Web security configurations
5. **Compliance** - GDPR, privacy, data management

## Security Posture

**Overall Security Posture:** Moderate - good foundation, with several
improvements still needed before production.

### Current Strengths

- Secure token storage with `flutter_secure_storage`
- Automatic token refresh mechanism
- Proper environment variable management
- HTTPS support in production
- **SSL certificate pinning is implemented** (`lib/core/network/ssl_pinning.dart`),
  enabled by default in staging and production

<!-- symbol: lib/core/network/ssl_pinning.dart SslPinning -->

- Good architecture foundation

### Critical / high-attention items

- SSL pinning ships but is inert until you set `API_SSL_FINGERPRINTS`. A
  missing fingerprint list is logged and asserts in debug builds, and a
  staging or production release build refuses to start without it (set
  `ENABLE_SSL_PINNING=false` to opt out explicitly)
- No code obfuscation in release (when you ship production)
- Your release keystore: the build never debug-signs, and refuses a release build until `android/key.properties` exists
- Verify **`ApiLoggingInterceptor`** redaction covers your tokens/payloads — see [audit](./audit.md)
- Security headers / web hardening for your hosting setup

## Implementation Priority

### Phase 1: Critical Security (Week 1)
1. SSL pinning fingerprints (configure, do not re-implement)
2. Code Obfuscation
3. Release signing keystore (the refusal ships; supply your key)
4. Log Sanitization
5. Security Headers

### Phase 2: High Priority (Week 2-3)
1. Network Security Config, only if a WebView or native SDK needs it (it does not cover the app's Dio/WebSocket traffic)
2. Root/Jailbreak Detection
3. Session Management
4. R8 keep rules, only if a release build breaks (R8 already runs)

### Phase 3: Compliance (Week 4)
1. GDPR Consent Management
2. Data Deletion
3. Data Export
4. Privacy Policy Integration

## Quick Reference

### Critical Fixes

- **[SSL Certificate Pinning](./implementation.md#1-ssl-certificate-pinning)** - implemented; configure your fingerprints
- **[Code Obfuscation](./implementation.md#2-code-obfuscation)** - Protect intellectual property
- **[Log Sanitization](./implementation.md#3-log-sanitization)** - Prevent sensitive data exposure
- **[Android Release Signing](./implementation.md#4-android-release-signing)** - the refusal ships; supply your keystore
- **[Security Headers](./implementation.md#5-security-headers)** - Essential for web security

### High Priority Fixes

- **[Network Security Config](./implementation.md#6-network-security-config)** - Android's platform stack (WebViews, native SDKs); the app's own traffic is protected in Dart
- **[Root/Jailbreak Detection](./implementation.md#7-rootjailbreak-detection-freerasp)** - Device security
- **[Session Management](./implementation.md#8-session-management-blueprint)** - Session timeout

### Compliance Features

- **[GDPR Consent Management](./implementation.md#9-gdpr-consent-blueprint)** - Privacy compliance

## Testing

### Security Testing Checklist

- [ ] Penetration testing
- [ ] Static analysis (`dart analyze`)
- [ ] Dynamic analysis on rooted/jailbroken devices
- [ ] Network testing with proxy tools (Burp Suite, OWASP ZAP)
- [ ] Security-focused code review
- [ ] Dependency scanning

### Testing Tools

1. **OWASP Mobile Security Testing Guide (MSTG)**
2. **MobSF (Mobile Security Framework)**
3. **Burp Suite** for network testing
4. **Frida** for dynamic analysis
5. **APKTool** for Android reverse engineering testing

## Standards & Compliance

- OWASP Mobile Top 10 guidelines
- Flutter Security Best Practices
- Android Security Guidelines
- iOS Security Guidelines
- GDPR compliance requirements

## Resources

### Documentation
- [OWASP Mobile Top 10](https://owasp.org/www-project-mobile-top-10/)
- [Flutter Security Best Practices](https://docs.flutter.dev/security)
- [Android Security Guidelines](https://developer.android.com/topic/security/best-practices)
- [iOS Security Guidelines](https://developer.apple.com/security/)

### Tools & Libraries
- `flutter_secure_storage` - Already in use
- SSL pinning - already implemented natively with `crypto` + `IOHttpClientAdapter`; no extra package needed
- `local_auth` - Biometric authentication
- `freerasp` - Root/jailbreak detection and other device checks; opt-in, not a default dependency ([section 7](./implementation.md#7-rootjailbreak-detection-freerasp))
- `encrypt` - Additional encryption

### Compliance Resources
- [GDPR Compliance Guide](https://gdpr.eu/)
- [OWASP Privacy Risks](https://owasp.org/www-project-privacy-risks/)

## Related Documentation

- [Common Tasks](../features/common-tasks.md) - Common development tasks
- [Performance](../performance/README.md) - Performance optimization
- [Accessibility](../accessibility/README.md) - Accessibility implementation
- [API Documentation](../../api/README.md) - Complete API reference

---

**Last Updated:** November 16, 2025


