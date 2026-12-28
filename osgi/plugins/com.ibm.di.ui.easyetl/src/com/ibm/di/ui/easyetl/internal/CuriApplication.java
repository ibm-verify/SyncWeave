/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.easyetl.internal;

import java.util.Arrays;
import java.util.HashSet;
import java.util.Set;

import com.ibm.di.ui.curi.CuriHandler;
import com.ibm.di.ui.curi.CustomMedia2JaxbJSONProvider;

public class CuriApplication extends jakarta.ws.rs.core.Application {

    @SuppressWarnings("unused")
    private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

    @Override
    public Set<Class<?>> getClasses() {
        return new HashSet<>(Arrays.asList(
            AppInitializer.class,
            CuriHandler.class,
            CustomMedia2JaxbJSONProvider.class
        ));
    }
}
