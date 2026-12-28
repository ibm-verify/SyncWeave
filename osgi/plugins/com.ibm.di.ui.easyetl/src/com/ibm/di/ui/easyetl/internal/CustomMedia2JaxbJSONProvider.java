/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.ui.easyetl.internal;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.annotation.Annotation;
import java.lang.reflect.Type;

import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.WebApplicationException;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.MultivaluedMap;
import jakarta.ws.rs.ext.MessageBodyReader;
import jakarta.ws.rs.ext.MessageBodyWriter;
import jakarta.ws.rs.ext.Provider;

import com.fasterxml.jackson.jakarta.rs.json.JacksonXmlBindJsonProvider;

import com.ibm.di.ui.easyetl.bind.Logsearch;

/**
 * Delegates to the Jackson JSON reader/writer. <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 * 
 * @since 7.2
 */
@Provider
@Consumes( { CustomMedia2JaxbJSONProvider.MT_LOGSEARCH })
@Produces( { CustomMedia2JaxbJSONProvider.MT_LOGSEARCH })

public class CustomMedia2JaxbJSONProvider implements MessageBodyReader<Object>, MessageBodyWriter<Object> {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;
	
	public final static String MT_LOGSEARCH = "application/json+log";

	private JacksonXmlBindJsonProvider provider;

	public CustomMedia2JaxbJSONProvider() {
		provider = new JacksonXmlBindJsonProvider();
	}

	public long getSize(Object arg0, Class<?> arg1, Type arg2, Annotation[] arg3, MediaType arg4) {
		return provider.getSize(arg0, arg1, arg2, arg3, arg4);
	}

	public boolean isWriteable(Class<?> arg0, Type arg1, Annotation[] arg2, MediaType arg3) {
		boolean writable;
		if(arg0 == Logsearch.class)
			writable = true;
		else
			writable = provider.isWriteable(arg0, arg1, arg2, MediaType.APPLICATION_JSON_TYPE);
		return writable;
	}

	public void writeTo(Object arg0, Class<?> arg1, Type arg2, Annotation[] arg3, MediaType arg4,
			MultivaluedMap<String, Object> arg5, OutputStream arg6) throws IOException, WebApplicationException {
		provider.writeTo(arg0, arg1, arg2, arg3, MediaType.APPLICATION_JSON_TYPE, arg5, arg6);
	}

	public boolean isReadable(Class<?> arg0, Type arg1, Annotation[] arg2, MediaType arg3) {
		boolean readable;
		if(arg0 == Logsearch.class)
			readable = true;
		else
			readable = provider.isReadable(arg0, arg1, arg2, arg3);
		return readable;
	}

	public Object readFrom(Class<Object> arg0, Type arg1, Annotation[] arg2, MediaType arg3, MultivaluedMap<String, String> arg4,
			InputStream arg5) throws IOException, WebApplicationException {
		return provider.readFrom(arg0, arg1, arg2, arg3, arg4, arg5);
	}
}
