/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.web.common.internal.jaxrs;

import java.lang.reflect.Proxy;
import java.util.Collections;
import java.util.Locale;

import javax.servlet.DispatcherType;
import javax.servlet.ServletConfig;
import javax.servlet.ServletException;
import javax.servlet.ServletOutputStream;
import javax.servlet.WriteListener;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;

import jakarta.ws.rs.core.Application;

import org.slf4j.Logger;
import org.slf4j.LoggerFactory;

/**
 * Extension of {@link JaxRsServlet} that automatically sends a synthetic
 * initialization request ({@code GET /init}, Content-Type {@code tdi/init})
 * to the JAX-RS application once the servlet is initialized.
 */
public class JaxRsInitializableServlet extends JaxRsServlet {

    private static final long serialVersionUID = 1L;

    private static final Logger log = LoggerFactory.getLogger(JaxRsInitializableServlet.class);

    private static final String INIT_CONTENT_TYPE = "tdi/init";

    public JaxRsInitializableServlet() {
        super();
    }

    public JaxRsInitializableServlet(Application appInstance) {
        super(appInstance);
    }

    @Override
    public void init(ServletConfig config) throws ServletException {
        super.init(config);
        fireInitRequest();
    }

    private void fireInitRequest() {
        // The init request is a synthetic call; a failure must not prevent the
        // servlet from serving real requests.
        try {
            service(createRequestProxy(), createResponseProxy());
        } catch (Exception e) {
            log.warn("JAX-RS initialization request failed", e);
        }
    }

    private HttpServletRequest createRequestProxy() {
        return (HttpServletRequest) Proxy.newProxyInstance(
            getClass().getClassLoader(),
            new Class<?>[]{HttpServletRequest.class},
            (proxy, method, args) -> {
                switch (method.getName()) {
                    case "getMethod": return "GET";
                    case "getRequestURI": return "/init";
                    case "getRequestURL":
                        return new StringBuffer("http://localhost/init");
                    case "getScheme": return "http";
                    case "getServerName": return "localhost";
                    case "getServerPort": return Integer.valueOf(80);
                    case "getContextPath": return "";
                    case "getServletPath": return "";
                    case "getPathInfo": return "/init";
                    case "getQueryString": return null;
                    case "getContentType": return INIT_CONTENT_TYPE;
                    case "getContentLength": return Integer.valueOf(-1);
                    case "getContentLengthLong": return Long.valueOf(-1L);
                    case "getHeader":
                        return "Content-Type".equalsIgnoreCase((String) args[0]) ? INIT_CONTENT_TYPE : null;
                    case "getHeaderNames": return Collections.enumeration(Collections.singleton("Content-Type"));
                    case "getHeaders":
                        return "Content-Type".equalsIgnoreCase((String) args[0])
                                ? Collections.enumeration(Collections.singleton(INIT_CONTENT_TYPE))
                                : Collections.emptyEnumeration();
                    case "getParameterMap": return Collections.emptyMap();
                    case "getParameterNames": return Collections.emptyEnumeration();
                    case "getAttribute": return null;
                    case "getAttributeNames": return Collections.emptyEnumeration();
                    case "getLocale": return Locale.getDefault();
                    case "getLocales": return Collections.enumeration(Collections.singleton(Locale.getDefault()));
                    case "getDispatcherType": return DispatcherType.REQUEST;
                    case "getServletContext": return getServletContext();
                    case "isAsyncSupported":
                    case "isAsyncStarted":
                    case "isSecure":
                        return Boolean.FALSE;
                    case "hashCode": return Integer.valueOf(System.identityHashCode(proxy));
                    case "equals": return Boolean.valueOf(proxy == args[0]);
                    case "toString": return "JaxRsInitRequest";
                }
                return defaultValue(method.getReturnType());
            }
        );
    }

    private HttpServletResponse createResponseProxy() {
        return (HttpServletResponse) Proxy.newProxyInstance(
            getClass().getClassLoader(),
            new Class<?>[]{HttpServletResponse.class},
            (proxy, method, args) -> {
                switch (method.getName()) {
                    case "getOutputStream":
                        return new ServletOutputStream() {
                            public void write(int b) {}
                            public boolean isReady() { return true; }
                            public void setWriteListener(WriteListener l) {}
                        };
                    case "getStatus": return Integer.valueOf(200);
                    case "getCharacterEncoding": return "UTF-8";
                    case "getBufferSize": return Integer.valueOf(8192);
                    case "getHeaderNames": return Collections.emptyList();
                    case "getHeaders": return Collections.emptyList();
                    case "getLocale": return Locale.getDefault();
                    case "hashCode": return Integer.valueOf(System.identityHashCode(proxy));
                    case "equals": return Boolean.valueOf(proxy == args[0]);
                    case "toString": return "JaxRsInitResponse";
                }
                return defaultValue(method.getReturnType());
            }
        );
    }

    private static Object defaultValue(Class<?> returnType) {
        if (returnType == boolean.class) {
            return Boolean.FALSE;
        } else if (returnType == int.class) {
            return Integer.valueOf(0);
        } else if (returnType == long.class) {
            return Long.valueOf(0L);
        }
        return null;
    }
}
