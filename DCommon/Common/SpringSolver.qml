pragma Singleton

import QtQuick
import Quickshell

Singleton {
    function _coefficientsFallback(stiffness, damping, mass, dt) {
        const k = Math.max(0.0001, stiffness);
        const m = Math.max(0.0001, mass);
        const c = Math.max(0, damping);
        const w0 = Math.sqrt(k / m);
        const zeta = c / (2 * Math.sqrt(k * m));
        if (zeta < 0.9999) {
            const wd = w0 * Math.sqrt(1 - zeta * zeta);
            const e = Math.exp(-zeta * w0 * dt);
            const cos = Math.cos(wd * dt);
            const sin = Math.sin(wd * dt);
            const zRatio = (zeta * w0) / wd;
            const a00 = e * (cos + zRatio * sin);
            const a01 = e * (sin / wd);
            const a10 = -e * (w0 * w0 / wd) * sin;
            const a11 = e * (cos - zRatio * sin);
            return [a00, a01, a10, a11];
        }
        if (zeta <= 1.0001) {
            const e = Math.exp(-w0 * dt);
            return [e * (1 + w0 * dt), e * dt, -e * w0 * w0 * dt, e * (1 - w0 * dt)];
        }
        const s = Math.sqrt(zeta * zeta - 1);
        const r1 = -w0 * (zeta - s);
        const r2 = -w0 * (zeta + s);
        const denom = r1 - r2;
        const e1 = Math.exp(r1 * dt);
        const e2 = Math.exp(r2 * dt);
        const a00 = (r1 * e2 - r2 * e1) / denom;
        const a01 = (e1 - e2) / denom;
        const a10 = r1 * r2 * (e2 - e1) / denom;
        const a11 = (r1 * e1 - r2 * e2) / denom;
        return [a00, a01, a10, a11];
    }

    function coefficients(stiffness, damping, mass, seconds) {
        if (typeof Quickshell.springCoefficients === "function")
            return Quickshell.springCoefficients(stiffness, damping, mass, seconds);
        return _coefficientsFallback(stiffness, damping, mass, seconds);
    }

    function frameCoefficients(stiffness, damping, mass, frameTime) {
        if (typeof Quickshell.springFrameCoefficients === "function")
            return Quickshell.springFrameCoefficients(stiffness, damping, mass, frameTime);
        return _coefficientsFallback(stiffness, damping, mass, frameTime);
    }
}
