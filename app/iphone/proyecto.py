#!/usr/bin/env python3
# -*- coding: utf-8 -*-
"""
proyecto.py — el proyecto de Xcode de la app de iPhone, escrito a partir de las mismas fuentes que construir.sh (24 dic 2026).
Solo hace falta para un iPhone de verdad: lo firma Xcode con la cuenta de Apple de cada uno. No se guarda en git; se rehace cada vez.

  python3 app/iphone/proyecto.py [--equipo ID] [--panel URL] [--carpeta RUTA]     → app/hecha.noindex/iphone/UrsaOS.xcodeproj

Los identificadores llevan el del equipo detrás: Apple no deja que dos cuentas usen el mismo.
"""
import hashlib
import json
import os
import plistlib
import re
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(AQUI)
HECHA = os.path.join(APP, "hecha.noindex", "iphone")


def fuentes():
    """Las de construir.sh, leídas de los mismos fuentes.sh: cada lista está en un solo sitio."""
    def lista(de):
        with open(os.path.join(APP, de, "fuentes.sh"), encoding="utf-8") as f:
            return re.search(r"for x in ([a-z/ -]+); do", f.read()).group(1).split()
    todas = sorted(os.path.relpath(os.path.join(d, x), APP) for c in lista("iphone") for d, _, xs in os.walk(os.path.join(APP, "fuentes", c)) for x in xs if x.endswith(".swift"))
    return (todas + ["iphone/iphone.swift", "iphone/movil.swift"], ["fuentes/%s.swift" % x for x in lista("widgets")] + ["widgets/pintor.swift"])


def _id(s):
    return hashlib.md5(s.encode()).hexdigest()[:24].upper()


def _plist(ruta):
    with open(ruta, "rb") as f:
        return plistlib.load(f)


def _escribe(ruta, d):
    with open(ruta, "wb") as f:
        plistlib.dump(d, f)


def generar(equipo="", panel="", carpeta="", salida=HECHA):
    cola = ("." + equipo.lower()) if equipo else ""
    ident, grupo = "local.ursaos.movil" + cola, "group.local.ursaos.movil" + cola
    prep = os.path.join(salida, "preparado")
    os.makedirs(prep, exist_ok=True)
    app = _plist(os.path.join(AQUI, "info.plist"))
    app.update(CFBundleIdentifier="$(PRODUCT_BUNDLE_IDENTIFIER)", UrsaGrupo=grupo, UIUserInterfaceStyle="Automatic")
    app.pop("CFBundleIcons", None)
    app["CFBundleIcons"] = {"CFBundlePrimaryIcon": {"CFBundleIconFiles": ["icono"]}}
    w = _plist(os.path.join(APP, "widgets", "info.plist"))
    for k in ("LSMinimumSystemVersion", "CFBundleSupportedPlatforms"):
        w.pop(k, None)
    w.update(CFBundleIdentifier="$(PRODUCT_BUNDLE_IDENTIFIER)", CFBundleExecutable="$(EXECUTABLE_NAME)", CFBundleShortVersionString=app["CFBundleShortVersionString"], CFBundleVersion=app["CFBundleVersion"], UrsaGrupo=grupo)
    app["CFBundleExecutable"] = "$(EXECUTABLE_NAME)"
    for d in (app, w):
        if panel:
            d["UrsaPanel"] = panel
    if carpeta:
        app["UrsaCarpeta"] = carpeta
    _escribe(os.path.join(prep, "app.plist"), app)
    _escribe(os.path.join(prep, "widgets.plist"), w)
    _escribe(os.path.join(prep, "permisos.plist"), {"com.apple.security.application-groups": [grupo]})
    f_app, f_wid = fuentes()
    iconos = [os.path.join(prep, x) for x in ("icono@2x.png", "icono@3x.png") if os.path.exists(os.path.join(prep, x))]
    objs, ref = {}, {}

    def fichero(ruta, tipo):
        i = _id("ref" + ruta)
        objs[i] = {"isa": "PBXFileReference", "lastKnownFileType": tipo, "path": ruta, "name": os.path.basename(ruta), "sourceTree": "<absolute>"}
        ref[ruta] = i
        return i

    def fase(blanco, isa, rutas, tipo):
        fs = []
        for r in rutas:
            b = _id("build" + blanco + r)
            objs[b] = {"isa": "PBXBuildFile", "fileRef": ref.get(r) or fichero(r, tipo)}
            fs.append(b)
        i = _id(isa + blanco)
        objs[i] = {"isa": isa, "buildActionMask": "2147483647", "files": fs, "runOnlyForDeploymentPostprocessing": "0"}
        return i

    def ajustes(nombre, **que):
        i, c = _id("lista" + nombre), _id("config" + nombre)
        objs[c] = {"isa": "XCBuildConfiguration", "name": "Release", "buildSettings": que}
        objs[i] = {"isa": "XCConfigurationList", "buildConfigurations": [c], "defaultConfigurationIsVisible": "0", "defaultConfigurationName": "Release"}
        return i

    comun = {"SWIFT_VERSION": "5.0", "IPHONEOS_DEPLOYMENT_TARGET": "26.0", "TARGETED_DEVICE_FAMILY": "1", "SDKROOT": "iphoneos", "CODE_SIGN_STYLE": "Automatic", "DEVELOPMENT_TEAM": equipo, "GENERATE_INFOPLIST_FILE": "NO",
             "CODE_SIGN_ENTITLEMENTS": os.path.join(prep, "permisos.plist"), "SWIFT_OPTIMIZATION_LEVEL": "-O", "SWIFT_COMPILATION_MODE": "wholemodule", "ENABLE_USER_SCRIPT_SANDBOXING": "YES", "ALWAYS_SEARCH_USER_PATHS": "NO"}
    pa, pw = _id("producto app"), _id("producto widget")
    objs[pa] = {"isa": "PBXFileReference", "explicitFileType": "wrapper.application", "includeInIndex": "0", "path": "UrsaOS.app", "sourceTree": "BUILT_PRODUCTS_DIR"}
    objs[pw] = {"isa": "PBXFileReference", "explicitFileType": "wrapper.app-extension", "includeInIndex": "0", "path": "Widgets.appex", "sourceTree": "BUILT_PRODUCTS_DIR"}
    abs_ = lambda l: [os.path.join(APP, x) for x in l]
    tw, ta, raiz = _id("blanco widget"), _id("blanco app"), _id("proyecto")
    fw = fase("w", "PBXSourcesBuildPhase", abs_(f_wid), "sourcecode.swift")
    objs[tw] = {"isa": "PBXNativeTarget", "name": "Widgets", "productName": "Widgets", "productReference": pw, "productType": "com.apple.product-type.app-extension", "buildPhases": [fw], "buildRules": [], "dependencies": [],
                "buildConfigurationList": ajustes("w", **dict(comun, PRODUCT_BUNDLE_IDENTIFIER=ident + ".widgets", PRODUCT_NAME="Widgets", INFOPLIST_FILE=os.path.join(prep, "widgets.plist"), APPLICATION_EXTENSION_API_ONLY="YES",
                                                             SKIP_INSTALL="YES", LD_RUNPATH_SEARCH_PATHS="$(inherited) @executable_path/Frameworks @executable_path/../../Frameworks"))}
    fa, fr = fase("a", "PBXSourcesBuildPhase", abs_(f_app), "sourcecode.swift"), fase("a", "PBXResourcesBuildPhase", iconos, "image.png")
    mete, bm = _id("meter widget"), _id("build meter")
    objs[bm] = {"isa": "PBXBuildFile", "fileRef": pw, "settings": {"ATTRIBUTES": ["RemoveHeadersOnCopy"]}}
    objs[mete] = {"isa": "PBXCopyFilesBuildPhase", "buildActionMask": "2147483647", "dstPath": "", "dstSubfolderSpec": "13", "files": [bm], "name": "Widgets", "runOnlyForDeploymentPostprocessing": "0"}
    px, dep = _id("proxy"), _id("dependencia")
    objs[px] = {"isa": "PBXContainerItemProxy", "containerPortal": raiz, "proxyType": "1", "remoteGlobalIDString": tw, "remoteInfo": "Widgets"}
    objs[dep] = {"isa": "PBXTargetDependency", "target": tw, "targetProxy": px}
    objs[ta] = {"isa": "PBXNativeTarget", "name": "UrsaOS", "productName": "UrsaOS", "productReference": pa, "productType": "com.apple.product-type.application", "buildPhases": [fa, fr, mete], "buildRules": [], "dependencies": [dep],
                "buildConfigurationList": ajustes("a", **dict(comun, PRODUCT_BUNDLE_IDENTIFIER=ident, PRODUCT_NAME="UrsaOS", INFOPLIST_FILE=os.path.join(prep, "app.plist"), LD_RUNPATH_SEARCH_PATHS="$(inherited) @executable_path/Frameworks"))}
    grupo_, prods = _id("grupo"), _id("productos")
    objs[prods] = {"isa": "PBXGroup", "children": [pa, pw], "name": "Products", "sourceTree": "<group>"}
    objs[grupo_] = {"isa": "PBXGroup", "children": sorted(set(ref.values())) + [prods], "sourceTree": "<group>"}
    objs[raiz] = {"isa": "PBXProject", "attributes": {"LastUpgradeCheck": "2700"}, "buildConfigurationList": ajustes("p"), "compatibilityVersion": "Xcode 15.0", "developmentRegion": "es", "hasScannedForEncodings": "0",
                  "knownRegions": ["es", "Base"], "mainGroup": grupo_, "productRefGroup": prods, "projectDirPath": "", "projectRoot": "", "targets": [ta, tw]}
    d = os.path.join(salida, "UrsaOS.xcodeproj")
    os.makedirs(d, exist_ok=True)
    # Un .pbxproj admite también el formato de texto de siempre con comillas de JSON y «=» y «;»: es lo que se escribe
    with open(os.path.join(d, "project.pbxproj"), "w", encoding="utf-8") as f:
        f.write("// !$*UTF8*$!\n" + _texto({"archiveVersion": "1", "classes": {}, "objectVersion": "60", "objects": objs, "rootObject": raiz}) + "\n")
    return d, ident


def _texto(x):
    if isinstance(x, dict):
        return "{\n" + "".join("%s = %s;\n" % (json.dumps(k, ensure_ascii=False), _texto(v)) for k, v in x.items()) + "}"
    if isinstance(x, (list, tuple)):
        return "(\n" + "".join(_texto(v) + ",\n" for v in x) + ")"
    return json.dumps(str(x), ensure_ascii=False)


if __name__ == "__main__":
    a = sys.argv[1:]
    op = lambda n: a[a.index(n) + 1] if n in a and a.index(n) + 1 < len(a) else ""
    print("\n".join(generar(op("--equipo"), op("--panel"), op("--carpeta"))))
