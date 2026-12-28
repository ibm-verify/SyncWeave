/*
 * Copyright contributors to the SyncWeave project
 *
 * SPDX-License-Identifier: Apache-2.0
 */
package com.ibm.di.web.common.atom.app;

import java.util.ArrayList;
import java.util.List;

import jakarta.xml.bind.JAXBContext;
import jakarta.xml.bind.JAXBException;
import jakarta.xml.bind.Unmarshaller;
import jakarta.xml.bind.annotation.XmlAccessType;
import jakarta.xml.bind.annotation.XmlAccessorType;
import jakarta.xml.bind.annotation.XmlElement;
import jakarta.xml.bind.annotation.XmlRootElement;
import jakarta.xml.bind.annotation.XmlType;

/**
 * Represents an AtomPub service document.
 * Custom implementation to avoid OSGi/JAXB classloading issues with Apache Wink.
 */
@XmlAccessorType(XmlAccessType.FIELD)
@XmlType(name = "service", namespace = "http://www.w3.org/2007/app", propOrder = {
    "workspace"
})
@XmlRootElement(name = "service", namespace = "http://www.w3.org/2007/app")
public class AppService {
    
    @XmlElement(namespace = "http://www.w3.org/2007/app")
    private List<AppWorkspace> workspace;
    
    public AppService() {
    }
    
    public List<AppWorkspace> getWorkspace() {
        if (workspace == null) {
            workspace = new ArrayList<AppWorkspace>();
        }
        return workspace;
    }
    
    public void setWorkspace(List<AppWorkspace> workspace) {
        this.workspace = workspace;
    }
    
    public static Unmarshaller getUnmarshaller() {
        try {
            return JAXBContext.newInstance(AppService.class).createUnmarshaller();
        } catch (JAXBException e) {
            throw new RuntimeException(e);
        }
    }
}