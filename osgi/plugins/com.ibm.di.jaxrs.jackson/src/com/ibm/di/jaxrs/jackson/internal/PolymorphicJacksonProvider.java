/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.jaxrs.jackson.internal;

import java.io.IOException;
import java.io.InputStream;
import java.io.OutputStream;
import java.lang.annotation.Annotation;
import java.lang.reflect.Type;

import jakarta.ws.rs.Consumes;
import jakarta.ws.rs.Produces;
import jakarta.ws.rs.core.MediaType;
import jakarta.ws.rs.core.MultivaluedMap;
import jakarta.ws.rs.ext.MessageBodyReader;
import jakarta.ws.rs.ext.MessageBodyWriter;
import jakarta.ws.rs.ext.Provider;

import com.fasterxml.jackson.annotation.JsonInclude;
import com.fasterxml.jackson.annotation.JsonTypeInfo;
import com.fasterxml.jackson.annotation.JsonTypeInfo.As;
import com.fasterxml.jackson.databind.AnnotationIntrospector;
import com.fasterxml.jackson.databind.DeserializationFeature;
import com.fasterxml.jackson.databind.ObjectMapper;
import com.fasterxml.jackson.databind.introspect.JacksonAnnotationIntrospector;
import com.fasterxml.jackson.databind.jsontype.TypeIdResolver;
import com.fasterxml.jackson.databind.jsontype.TypeResolverBuilder;
import com.fasterxml.jackson.databind.JavaType;
import com.fasterxml.jackson.module.jakarta.xmlbind.JakartaXmlBindAnnotationIntrospector;

/**
 * JAX-RS {@link MessageBodyReader} / {@link MessageBodyWriter} that serializes
 * and deserializes JSON using a custom {@link ObjectMapper} configured to
 * support polymorphic JAXB objects, by including additional type data into the
 * returned serialized JSON payload. <br>
 * <br>
 * <b>Note:</b> This class is for internal usage only. Any dependency from the
 * end-user will not be supported. Changes to this class will happen without a
 * warning.
 *
 * @since 7.2
 */
@Provider
@Consumes( { MediaType.APPLICATION_JSON, "text/json" })
@Produces( { MediaType.APPLICATION_JSON, "text/json" })
public class PolymorphicJacksonProvider implements MessageBodyReader<Object>, MessageBodyWriter<Object> {
	/**
	 * Copyright.
	 */
	@SuppressWarnings("unused")
	private static final String COPYRIGHT = com.ibm.di.CopyRight.OBJECT_CODE;

	private final ObjectMapper mapper;

	public PolymorphicJacksonProvider() {
		this(null, null);
	}

	public PolymorphicJacksonProvider(ResolvableTypesFilter filter, TypeIdResolver res) {
		mapper = getCustomObjectMapper(filter, res);
	}

	/**
	 * @param filter
	 * @param res
	 * @return the configured ObjectMapper
	 */
	private static ObjectMapper getCustomObjectMapper(final ResolvableTypesFilter filter, TypeIdResolver res) {
		ObjectMapper om = new ObjectMapper();

		// Don't write useless information out.
		om.setSerializationInclusion(JsonInclude.Include.NON_NULL);

		// Configure to ignore unknown properties (like @type field sent by frontend)
		// This prevents "Unrecognized field" errors when deserializing JSON
		om.configure(DeserializationFeature.FAIL_ON_UNKNOWN_PROPERTIES, false);

		// Create annotation introspectors - cast to AnnotationIntrospector for Jackson 2.15.2 compatibility
		AnnotationIntrospector jaxbIntrospector = new JakartaXmlBindAnnotationIntrospector(om.getTypeFactory());
		AnnotationIntrospector jacksonIntrospector = new JacksonAnnotationIntrospector();
		AnnotationIntrospector pair = AnnotationIntrospector.pair(jaxbIntrospector, jacksonIntrospector);
		om.setAnnotationIntrospector(pair);

		if (res != null) {
			// Plug into the default resolving mechanism to annotate some of the
			// classes and provide polymorphic capabilities.
			// Cast the result of init() to the public TypeResolverBuilder<?> interface
			// so that .inclusion() and .typeProperty() resolve via the public API,
			// avoiding access-restriction warnings on StdTypeResolverBuilder internals.
			TypeResolverBuilder<?> typer = new ObjectMapper.DefaultTypeResolverBuilder(
					ObjectMapper.DefaultTyping.JAVA_LANG_OBJECT) {
				private static final long serialVersionUID = 1L;

				@Override
				public boolean useForType(JavaType type) {
					return !filter.isTypeResolvable(type);
				}
			};
			typer = ((TypeResolverBuilder<?>) typer.init(JsonTypeInfo.Id.CUSTOM, res))
					.inclusion(As.PROPERTY)
					.typeProperty("@type");
			om.setDefaultTyping(typer);
		}

		return om;
	}

	// -----------------------------------------------------------------------
	// MessageBodyReader
	// -----------------------------------------------------------------------

	/*
	 * @see jakarta.ws.rs.ext.MessageBodyReader#isReadable
	 */
	public boolean isReadable(Class<?> type, Type genericType, Annotation[] annotations, MediaType mediaType) {
		return mediaType != null && (mediaType.isCompatible(MediaType.APPLICATION_JSON_TYPE)
				|| "text/json".equalsIgnoreCase(mediaType.toString().split(";")[0].trim()));
	}

	/*
	 * @see jakarta.ws.rs.ext.MessageBodyReader#readFrom
	 */
	public Object readFrom(Class<Object> type, Type genericType, Annotation[] annotations, MediaType mediaType,
			MultivaluedMap<String, String> httpHeaders, InputStream entityStream) throws IOException {
		JavaType javaType = mapper.getTypeFactory().constructType(genericType != null ? genericType : type);
		return mapper.readValue(entityStream, javaType);
	}

	// -----------------------------------------------------------------------
	// MessageBodyWriter
	// -----------------------------------------------------------------------

	/*
	 * @see jakarta.ws.rs.ext.MessageBodyWriter#isWriteable
	 */
	public boolean isWriteable(Class<?> type, Type genericType, Annotation[] annotations, MediaType mediaType) {
		return mediaType != null && (mediaType.isCompatible(MediaType.APPLICATION_JSON_TYPE)
				|| "text/json".equalsIgnoreCase(mediaType.toString().split(";")[0].trim()));
	}

	/*
	 * @see jakarta.ws.rs.ext.MessageBodyWriter#getSize
	 */
	public long getSize(Object value, Class<?> type, Type genericType, Annotation[] annotations, MediaType mediaType) {
		return -1;
	}

	/*
	 * @see jakarta.ws.rs.ext.MessageBodyWriter#writeTo
	 */
	public void writeTo(Object value, Class<?> type, Type genericType, Annotation[] annotations, MediaType mediaType,
			MultivaluedMap<String, Object> httpHeaders, OutputStream entityStream) throws IOException {
		mapper.writeValue(entityStream, value);
	}

}
