import 'dart:convert';import 'package:basic_utils/basic_utils.dart';import 'package:crypto/crypto.dart';
List<String> makeCert(int _){final k=CryptoUtils.generateRSAKeyPair();final priv=k.privateKey as RSAPrivateKey,pub=k.publicKey as RSAPublicKey;
  final csr=X509Utils.generateRsaCsrPem({'CN':'AroundSend'},priv,pub);
  return [X509Utils.generateSelfSignedCertificate(priv,csr,3650),CryptoUtils.encodeRSAPrivateKeyToPem(priv)];}
String printOf(List<int> der)=>sha256.convert(der).toString().toUpperCase();
String pemPrint(String pem)=>printOf(base64Decode(pem.split('\n').where((l)=>!l.startsWith('-')).join().trim()));
const _e=['🍄','🚀','🌙','🎸','🐼','🍋','⚓','🌵','🎈','🐙','🔑','🍉','🦊','🌈','⚽','🎲'];
String verifyCode(String a,String b){final h=sha256.convert(utf8.encode(([a.toUpperCase(),b.toUpperCase()]..sort()).join('|'))).bytes;return [for(var i=0;i<5;i++)_e[h[i]%16]].join(' ');}
