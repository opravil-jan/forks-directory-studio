/*
 *  Licensed to the Apache Software Foundation (ASF) under one
 *  or more contributor license agreements.  See the NOTICE file
 *  distributed with this work for additional information
 *  regarding copyright ownership.  The ASF licenses this file
 *  to you under the Apache License, Version 2.0 (the
 *  "License"); you may not use this file except in compliance
 *  with the License.  You may obtain a copy of the License at
 *
 *    http://www.apache.org/licenses/LICENSE-2.0
 *
 *  Unless required by applicable law or agreed to in writing,
 *  software distributed under the License is distributed on an
 *  "AS IS" BASIS, WITHOUT WARRANTIES OR CONDITIONS OF ANY
 *  KIND, either express or implied.  See the License for the
 *  specific language governing permissions and limitations
 *  under the License.
 *
 */

package org.apache.directory.studio.ldapbrowser.core;


import static org.junit.jupiter.api.Assertions.assertEquals;

import org.eclipse.osgi.util.NLS;
import org.junit.jupiter.api.Test;


/**
 * Tests the English texts of {@link BrowserCoreMessages}.
 */
public class BrowserCoreMessagesTest
{
    /**
     * BookmarkManager and SearchManager pass "" for the first copy and "2 ", "3 ", ... for the next
     * ones, so the text must not add a space after {0}.
     */
    @Test
    public void testCopyNameHasSingleSpaces()
    {
        assertEquals( "Copy of X", NLS.bind( BrowserCoreMessages.copy_n_of_s, "", "X" ) );
        assertEquals( "Copy 2 of X", NLS.bind( BrowserCoreMessages.copy_n_of_s, 2 + " ", "X" ) );
    }
}
