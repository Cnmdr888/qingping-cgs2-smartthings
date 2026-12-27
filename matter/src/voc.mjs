// QingSnow2App 4.5.6_0175 AppUtils::convert2CurrentUnitValue, ppb branch.
// An eTVOC estimate matching the vendor display, not a direct gas concentration.
export function vocIndexToPpb(index) {
    if (!Number.isFinite(index) || index < 0 || index > 500) return null;
    const ppb = (Math.log(Math.fround(501 - Math.fround(index))) - 6.24) * -2215.4;
    return Math.fround(Math.min(2999, ppb));
}
