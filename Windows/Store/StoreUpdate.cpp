#include <windows.h>
#include <XGameRuntime.h>

static HRESULT RunUpdate(XStoreContextHandle store, bool install)
{
    char identifier[XPACKAGE_IDENTIFIER_MAX_LENGTH]{};
    HRESULT hr = XPackageGetCurrentProcessPackageIdentifier(sizeof(identifier), identifier);
    if (FAILED(hr)) return hr;
    const char* id = identifier;
    XAsyncBlock operation{};
    if (install) {
        hr = XStoreDownloadAndInstallPackageUpdatesAsync(store, &id, 1, &operation);
        if (FAILED(hr)) return hr;
        hr = XAsyncGetStatus(&operation, true);
        if (FAILED(hr)) return hr;
        return XStoreDownloadAndInstallPackageUpdatesResult(&operation);
    }
    hr = XStoreQueryPackageUpdatesAsync(store, &id, 1, &operation);
    if (FAILED(hr)) return hr;
    hr = XAsyncGetStatus(&operation, true);
    if (FAILED(hr)) return hr;
    uint32_t count = 0;
    hr = XStoreQueryPackageUpdatesResultCount(&operation, &count);
    if (FAILED(hr)) return hr;
    if (count == 0) return S_FALSE;
    XStorePackageUpdate update{};
    return XStoreQueryPackageUpdatesResult(&operation, 1, &update);
}

extern "C" __declspec(dllexport) HRESULT DeskpondUpdate(BOOL install)
{
    HRESULT hr = XGameRuntimeInitialize();
    if (FAILED(hr)) return hr;
    XStoreContextHandle store = nullptr;
    hr = XStoreCreateContext(nullptr, &store);
    if (SUCCEEDED(hr)) {
        hr = RunUpdate(store, install != FALSE);
        XStoreCloseContextHandle(store);
    }
    XGameRuntimeUninitialize();
    return hr;
}
